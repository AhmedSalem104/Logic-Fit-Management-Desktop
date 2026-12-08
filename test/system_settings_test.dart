import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/navigation/assistant_local_preferences.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/settings/data/system_settings_repository.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';
import 'package:top_gym_app/features/settings/presentation/system_settings_screen.dart';
import 'package:top_gym_app/domain/app_brand.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The file-backed restart test closes one connection before opening the
  // same database again; Drift's debug duplicate-class warning is a false
  // positive for this deliberate sequential reopen.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  late AppDatabase db;
  late LocalAuthService auth;
  late LocalStaffSession owner;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    auth = LocalAuthService(db, iterations: 1000);
    owner = await auth.createFirstOwner(
      username: 'settings.owner',
      displayName: 'Settings Owner',
      password: 'settings-test-passphrase',
    );
  });

  tearDown(() async => db.close());

  test(
    'typed settings reject bad values and recover to safe defaults',
    () async {
      final repository = SystemSettingsRepository(db);
      final defaults = await repository.load();
      expect(defaults, const SystemSettings());
      expect(defaults.isValid, isTrue);
      expect(
        SystemSettings.fromStorageMap(const {
          'system_settings.club_name': 'TOP GYM',
        }).clubName,
        AppBrand.name,
      );
      expect(
        SystemSettings.fromStorageMap(const {
          'system_settings.club_name': 'My Custom Club',
        }).clubName,
        'My Custom Club',
      );
      expect(const SystemSettings(defaultPageId: 'settings').isValid, isTrue);
      expect(const SystemSettings(primaryColor: 0x1FF000000).isValid, isFalse);

      await db
          .into(db.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: 'system_settings.theme_mode',
              value: 'unknown-mode',
            ),
          );
      expect(await repository.load(), const SystemSettings());
      expect(db.schemaVersion, 18);
    },
  );

  test(
    'owner settings save atomically, audit locally, and do not enter outbox',
    () async {
      final repository = SystemSettingsRepository(db);
      final gym = GymRepository(db);
      await gym.createMember(
        actor: owner.id,
        memberCode: 'TG-SETTINGS-01',
        name: 'Synthetic Local Member',
        phone: '01000000031',
      );
      final beforeOutbox = await db.select(db.syncOutbox).get();
      final beforeAudit = await db.select(db.auditLogs).get();
      const changed = SystemSettings(
        primaryColor: 0xFF2563EB,
        secondaryColor: 0xFF059669,
        sidebarColor: 0xFF273244,
        themePreset: ThemePreset.modernBlue,
        themeMode: 'dark',
        clubName: 'Top Gym QA',
        clubPhone: '01000000031',
        clubAddress: 'Cairo',
        dateFormat: 'yyyy/MM/dd',
        defaultPageId: 'members',
        defaultPageSize: 25,
        density: SettingsDensity.compact,
        inAppNotifications: false,
        confirmSensitiveOperations: false,
      );
      expect(changed.isValid, isTrue);
      await repository.save(actorId: owner.id, settings: changed);

      expect(await repository.load(), changed);
      expect(
        await db.select(db.syncOutbox).get(),
        hasLength(beforeOutbox.length),
      );
      expect(
        await db.select(db.auditLogs).get(),
        hasLength(beforeAudit.length + 1),
      );
      expect(await db.select(db.members).get(), hasLength(1));

      await db.customStatement('''
        CREATE TRIGGER reject_settings_audit
        BEFORE INSERT ON audit_logs
        WHEN NEW.entity_type = 'system_settings'
        BEGIN SELECT RAISE(ABORT, 'forced settings audit failure'); END
      ''');
      await expectLater(
        repository.save(
          actorId: owner.id,
          settings: changed.copyWith(clubName: 'Must Roll Back'),
        ),
        throwsA(anything),
      );
      await db.customStatement('DROP TRIGGER reject_settings_audit');
      expect(await repository.load(), changed);
      expect(
        await db.select(db.auditLogs).get(),
        hasLength(beforeAudit.length + 1),
      );
    },
  );

  test(
    'role authorization allows staff theme only and denies protected changes',
    () async {
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'settings.staff',
        displayName: 'Settings Staff',
        password: 'settings-staff-passphrase',
        role: StaffRole.staff,
      );
      final repository = SystemSettingsRepository(db);
      await repository.save(
        actorId: staff.id,
        settings: const SystemSettings(themeMode: 'dark'),
      );
      await expectLater(
        repository.save(
          actorId: staff.id,
          settings: const SystemSettings(clubName: 'Changed by staff'),
        ),
        throwsA(isA<SettingsValidationException>()),
      );
      await expectLater(
        repository.save(
          actorId: staff.id,
          settings: const SystemSettings(sidebarColor: 0xFF273244),
        ),
        throwsA(isA<SettingsValidationException>()),
      );
      await expectLater(
        repository.save(
          actorId: 'disabled-or-missing',
          settings: const SystemSettings(themeMode: 'light'),
        ),
        throwsA(isA<SettingsValidationException>()),
      );
      expect((await repository.load()).clubName, AppBrand.name);
    },
  );

  test(
    'file-backed settings and existing member/outbox survive restart',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'top-gym-settings-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final path = '${directory.path}${Platform.pathSeparator}settings.sqlite';
      var fileDb = AppDatabase.forTesting(NativeDatabase(File(path)));
      final fileAuth = LocalAuthService(fileDb, iterations: 1000);
      final fileOwner = await fileAuth.createFirstOwner(
        username: 'file.owner',
        displayName: 'File Owner',
        password: 'file-settings-passphrase',
      );
      await GymRepository(fileDb).createMember(
        actor: fileOwner.id,
        memberCode: 'TG-FILE-01',
        name: 'Persistent Member',
        phone: '01000000032',
      );
      final expectedOutbox = await fileDb.select(fileDb.syncOutbox).get();
      await SystemSettingsRepository(fileDb).save(
        actorId: fileOwner.id,
        settings: const SystemSettings(
          clubName: 'Persistent Club',
          themeMode: 'dark',
          sidebarColor: 0xFF273244,
        ),
      );
      await fileDb.close();

      fileDb = AppDatabase.forTesting(NativeDatabase(File(path)));
      addTearDown(fileDb.close);
      expect(
        await SystemSettingsRepository(fileDb).load(),
        const SystemSettings(
          clubName: 'Persistent Club',
          themeMode: 'dark',
          sidebarColor: 0xFF273244,
        ),
      );
      expect(await fileDb.select(fileDb.members).get(), hasLength(1));
      expect(await fileDb.select(fileDb.syncOutbox).get(), expectedOutbox);
      expect(
        await fileDb
            .customSelect('PRAGMA integrity_check')
            .getSingle()
            .then((row) => row.read<String>('integrity_check')),
        'ok',
      );
    },
  );

  test('central route registry has unique route names and role metadata', () {
    final names = AppRouteRegistry.routes.map((route) => route.routeName);
    expect(names.toSet(), hasLength(AppRouteRegistry.routes.length));
    expect(
      AppRouteRegistry.routes.every(
        (route) => route.canAccess(StaffRole.owner),
      ),
      isTrue,
    );
    expect(AppRouteRegistry.of(AppRouteId.settings).routeName, '/settings');
    for (final id in [
      AppRouteId.storeDashboard,
      AppRouteId.storePurchases,
      AppRouteId.storeSuppliers,
      AppRouteId.storeInventory,
      AppRouteId.storeReturns,
      AppRouteId.storeReports,
    ]) {
      expect(AppRouteRegistry.of(id).canAccess(StaffRole.staff), isFalse);
      expect(AppRouteRegistry.of(id).canAccess(StaffRole.manager), isTrue);
    }
    for (final id in [
      AppRouteId.storeProducts,
      AppRouteId.storeSales,
      AppRouteId.storeCustomers,
    ]) {
      expect(AppRouteRegistry.of(id).canAccess(StaffRole.staff), isTrue);
    }
  });

  test('interactive controls use hand cursor and preserve disabled state', () {
    for (final brightness in Brightness.values) {
      final theme = buildTopGymTheme(brightness);
      final hovered = const <WidgetState>{WidgetState.hovered};
      final disabled = const <WidgetState>{WidgetState.disabled};
      final click = SystemMouseCursors.click;
      final basic = SystemMouseCursors.basic;

      expect(
        theme.filledButtonTheme.style!.mouseCursor!.resolve(hovered),
        click,
      );
      expect(
        theme.outlinedButtonTheme.style!.mouseCursor!.resolve(hovered),
        click,
      );
      expect(theme.textButtonTheme.style!.mouseCursor!.resolve(hovered), click);
      expect(theme.iconButtonTheme.style!.mouseCursor!.resolve(hovered), click);
      expect(theme.dataTableTheme.headingCellCursor!.resolve(hovered), click);
      expect(theme.dataTableTheme.dataRowCursor!.resolve(hovered), click);
      expect(theme.popupMenuTheme.mouseCursor!.resolve(hovered), click);
      expect(theme.switchTheme.mouseCursor!.resolve(hovered), click);
      expect(theme.checkboxTheme.mouseCursor!.resolve(hovered), click);
      expect(theme.radioTheme.mouseCursor!.resolve(hovered), click);
      expect(theme.tabBarTheme.mouseCursor!.resolve(hovered), click);
      expect(theme.listTileTheme.mouseCursor, WidgetStateMouseCursor.clickable);
      expect(
        theme.filledButtonTheme.style!.mouseCursor!.resolve(disabled),
        basic,
      );
    }
  });

  testWidgets('settings retain five clear tabs and group related options', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) => db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _SettingsHarness(actorId: owner.id, canManageProtected: true),
      ),
    );
    await tester.pumpAndSettle();

    const sectionNames = [
      'appearance',
      'club',
      'display',
      'general',
      'synchronization',
    ];
    for (final section in sectionNames) {
      expect(find.byKey(ValueKey('settings-section-$section')), findsOneWidget);
    }
    final tabCursor = tester
        .widget<ChoiceChip>(
          find.byKey(const ValueKey('settings-section-appearance')),
        )
        .mouseCursor!;
    expect(tabCursor, WidgetStateMouseCursor.clickable);

    final sectionGroups = <String, List<String>>{
      'appearance': [
        'appearance-presets',
        'appearance-colors',
        'appearance-navigation',
        'appearance-preview',
        'appearance-login-background',
      ],
      'club': [],
      'display': ['display-language', 'display-date-time'],
      'general': ['general-about'],
    };
    for (final entry in sectionGroups.entries) {
      await tester.tap(find.byKey(ValueKey('settings-section-${entry.key}')));
      await tester.pumpAndSettle();
      for (final group in entry.value) {
        expect(
          find.byKey(ValueKey('settings-group-$group')),
          findsOneWidget,
          reason: 'Missing settings group $group in ${entry.key}.',
        );
      }
      if (entry.key == 'club') {
        expect(
          find.byKey(const ValueKey('settings-club-name')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('settings-club-phone')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('settings-club-address')),
          findsOneWidget,
        );
      }
      if (entry.key == 'appearance') {
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(const ValueKey('settings-chrome-colors-match')),
              )
              .mouseCursor,
          WidgetStateMouseCursor.clickable,
        );
        expect(
          tester.widget<ActionChip>(find.byType(ActionChip).first).mouseCursor,
          WidgetStateMouseCursor.clickable,
        );
      }
      expect(tester.takeException(), isNull);
    }

    for (final size in [
      const Size(1920, 1080),
      const Size(1366, 768),
      const Size(1024, 768),
      const Size(600, 800),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      for (final section in sectionNames) {
        final tab = find.byKey(ValueKey('settings-section-$section'));
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Settings tab $section at $size',
        );
      }
    }
  });

  testWidgets('settings preview, cancel, reset, save, and responsive layouts', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) => db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _SettingsHarness(actorId: owner.id, canManageProtected: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('page-title-settings')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-section-display')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-language-ar')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-language-en')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-section-appearance')));
    await tester.pumpAndSettle();

    final sidebarColor = find
        .byKey(const ValueKey('settings-sidebar-color'))
        .last;
    await tester.ensureVisible(sidebarColor);
    await tester.pumpAndSettle();
    await tester.tap(sidebarColor);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.drag(find.byType(Slider).first, const Offset(52, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(container.read(systemSettingsProvider).sidebarColor, isNot(0));
    expect(find.byKey(const ValueKey('settings-scroll-body')), findsOneWidget);
    expect(
      Theme.of(
        tester.element(find.byKey(const ValueKey('page-title-settings'))),
      ).textTheme.bodyMedium?.fontFamily,
      'Cairo',
    );

    final modernPreset = find.byKey(
      const ValueKey('settings-preset-modernBlue'),
    );
    await tester.ensureVisible(modernPreset);
    await tester.pumpAndSettle();
    await tester.tap(modernPreset);
    await tester.pumpAndSettle();
    expect(
      container.read(systemSettingsProvider).primaryColor,
      TopGymPresetColors.modernBlue.toARGB32(),
    );
    expect(
      Theme.of(
        tester.element(find.byKey(const ValueKey('page-title-settings'))),
      ).colorScheme.primary,
      TopGymPresetColors.modernBlue,
    );

    await tester.tap(find.byKey(const ValueKey('settings-theme-dark')));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.dark);
    await tester.tap(find.byKey(const ValueKey('settings-section-club')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('settings-club-name')),
      'Unsaved Club',
    );
    await tester.tap(find.byKey(const ValueKey('settings-cancel')));
    await tester.pumpAndSettle();
    expect(container.read(systemSettingsProvider).clubName, AppBrand.name);
    expect(container.read(themeModeProvider), ThemeMode.system);

    await tester.enterText(
      find.byKey(const ValueKey('settings-club-name')),
      'Saved Club',
    );
    await tester.tap(find.byKey(const ValueKey('settings-reset')));
    await tester.pumpAndSettle();
    expect(find.text(AppBrand.name), findsWidgets);
    await tester.enterText(
      find.byKey(const ValueKey('settings-club-name')),
      'Saved Club',
    );
    await tester.tap(find.byKey(const ValueKey('settings-save')));
    await tester.pumpAndSettle();
    expect((await SystemSettingsRepository(db).load()).clubName, 'Saved Club');

    for (final size in [
      const Size(1920, 1080),
      const Size(1366, 768),
      const Size(1024, 768),
      const Size(600, 800),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final layoutError = tester.takeException();
      expect(
        layoutError,
        isNull,
        reason: 'Settings layout at $size: $layoutError',
      );
    }
  });

  testWidgets('assistant settings persist launcher and sidebar preferences', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final preferences = AssistantLocalPreferences.instance;
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) => db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _SettingsHarness(actorId: owner.id, canManageProtected: true),
      ),
    );
    await tester.pumpAndSettle();

    final assistantTab = find.byKey(
      const ValueKey('settings-section-assistant'),
    );
    await tester.ensureVisible(assistantTab);
    await tester.tap(assistantTab);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('assistant-sidebar-width')),
      findsOneWidget,
    );
    expect(find.byType(SwitchListTile), findsNWidgets(9));

    // The list order is part of the actual settings card: local assistant,
    // launcher, motion, suggestions, history, favorites, recents, hover, density.
    await tester.tap(find.byType(SwitchListTile).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile).at(5));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile).at(6));
    await tester.pumpAndSettle();

    expect(preferences.launcherVisible, isFalse);
    expect(preferences.showFavorites, isFalse);
    expect(preferences.showRecent, isFalse);

    await preferences.load(userId: 'settings-sidebar-isolation-check');
    expect(preferences.launcherVisible, isTrue);
    expect(preferences.showFavorites, isTrue);
    expect(preferences.showRecent, isTrue);
    await preferences.load(userId: owner.id);
    expect(preferences.launcherVisible, isFalse);
    expect(preferences.showFavorites, isFalse);
    expect(preferences.showRecent, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('English locale persists and switches reading direction', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) => db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _SettingsHarness(actorId: owner.id, canManageProtected: true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-section-display')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-language-en')));
    await tester.pumpAndSettle();
    expect(container.read(systemSettingsProvider).locale, 'en');
    expect(
      tester
          .widget<Directionality>(find.byType(Directionality).first)
          .textDirection,
      TextDirection.ltr,
    );
    await tester.tap(find.byKey(const ValueKey('settings-save')));
    await tester.pumpAndSettle();
    expect((await SystemSettingsRepository(db).load()).locale, 'en');
  });

  testWidgets('owner selects and saves a local Logic Fit login background', (
    tester,
  ) async {
    const imageBytes = <int>[137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 0];
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) => db)],
    );
    final outboxBefore = await db.select(db.syncOutbox).get();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _SettingsHarness(
          actorId: owner.id,
          canManageProtected: true,
          pickLoginBackgroundImage: () async => XFile.fromData(
            Uint8List.fromList(imageBytes),
            name: 'login.png',
            mimeType: 'image/png',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final uploadButton = find.byKey(
      const ValueKey('settings-login-background-choose'),
    );
    await tester.ensureVisible(uploadButton);
    await tester.pumpAndSettle();
    await tester.tap(uploadButton);
    await tester.pumpAndSettle();
    expect(
      container.read(systemSettingsProvider).loginBackgroundImageData,
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('settings-save')));
    await tester.pumpAndSettle();
    final saved = await SystemSettingsRepository(db).load();
    expect(saved.loginBackgroundImageData, isNotNull);
    expect(await db.select(db.syncOutbox).get(), outboxBefore);
  });

  testWidgets('sidebar and top bar colors can be controlled independently', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) => db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _SettingsHarness(actorId: owner.id, canManageProtected: true),
      ),
    );
    await tester.pumpAndSettle();

    final navbarColor = find
        .byKey(const ValueKey('settings-navbar-color'))
        .last;
    await tester.ensureVisible(navbarColor);
    await tester.pumpAndSettle();
    await tester.tap(navbarColor);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider).first, const Offset(52, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(container.read(systemSettingsProvider).navbarColor, isNot(0));
    expect(container.read(systemSettingsProvider).sidebarColor, 0);

    final matchColors = find.byKey(
      const ValueKey('settings-chrome-colors-match'),
    );
    await tester.ensureVisible(matchColors);
    await tester.tap(matchColors);
    await tester.pumpAndSettle();
    expect(container.read(systemSettingsProvider).navbarColor, 0);
  });

  testWidgets(
    'owner role cannot replace missing effective settings permission',
    (tester) async {
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWith((ref) => db)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _SettingsHarness(actorId: owner.id, canManageProtected: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('settings-reset')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('settings-section-club')));
      await tester.pumpAndSettle();
      final nameField = tester.widget<TextField>(
        find.byKey(const ValueKey('settings-club-name')),
      );
      expect(nameField.enabled, isFalse);
    },
  );
}

class _SettingsHarness extends ConsumerWidget {
  const _SettingsHarness({
    required this.actorId,
    required this.canManageProtected,
    this.pickLoginBackgroundImage,
  });
  final String actorId;
  final bool canManageProtected;
  final Future<XFile?> Function()? pickLoginBackgroundImage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(systemSettingsProvider);
    return MaterialApp(
      locale: Locale(settings.locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildTopGymTheme(
        Brightness.light,
        primaryColor: Color(settings.primaryColor),
        secondaryColor: Color(settings.secondaryColor),
      ),
      darkTheme: buildTopGymTheme(
        Brightness.dark,
        primaryColor: Color(settings.primaryColor),
        secondaryColor: Color(settings.secondaryColor),
      ),
      themeMode: ref.watch(themeModeProvider),
      builder: (context, child) => Directionality(
        textDirection: settings.locale == 'en'
            ? TextDirection.ltr
            : TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: Scaffold(
        body: SystemSettingsScreen(
          actorId: actorId,
          canManageProtected: canManageProtected,
          pickLoginBackgroundImage: pickLoginBackgroundImage,
        ),
      ),
    );
  }
}
