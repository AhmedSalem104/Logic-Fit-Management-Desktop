import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/members_screen.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/features/settings/data/system_settings_repository.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:top_gym_app/l10n/message_dispatch.g.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

import 'test_fonts.dart';

void main() => registerLocalizationTests();

void registerLocalizationTests({bool native = false}) {
  setUpAll(loadTopGymTestFonts);
  tearDown(() => L10n.configure('ar'));

  if (!native) {
    test(
      'all ARB messages have English translations and preserve placeholders',
      () {
        final ar =
            jsonDecode(File('lib/l10n/app_ar.arb').readAsStringSync()) as Map;
        final en =
            jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
        expect(en.keys.toSet(), ar.keys.toSet());
        for (final entry in ar.entries) {
          if (entry.key.startsWith('@') || entry.value is! String) continue;
          final placeholders = RegExp(r'\{([^{}]+)\}')
              .allMatches(entry.value as String)
              .map((match) => match[1]!)
              .toSet()
              .toList();
          if (placeholders.isNotEmpty &&
              placeholders.every(
                (value) => RegExp(r'^arg\d+$').hasMatch(value),
              )) {
            placeholders.sort(
              (a, b) => int.parse(
                a.substring(3),
              ).compareTo(int.parse(b.substring(3))),
            );
          } else {
            placeholders.sort();
          }
          final arguments = List<Object?>.filled(placeholders.length, 'VALUE');
          expect(
            L10n.arabic.message(entry.key as String, arguments),
            isNotEmpty,
            reason: 'Arabic message dispatch is missing ${entry.key}',
          );
          expect(
            L10n.english.message(entry.key as String, arguments),
            isNotEmpty,
            reason: 'English message dispatch is missing ${entry.key}',
          );
        }
        for (final entry in legacyMessageKeys.entries) {
          final placeholders = RegExp(
            r'\{arg\d+\}',
          ).allMatches(entry.key).length;
          final translated = L10n.english.message(
            entry.value,
            List.filled(placeholders, 'DATA'),
          );
          expect(
            RegExp(r'[\u0621-\u064a]').hasMatch(translated),
            isFalse,
            reason: entry.value,
          );
        }
        expect(
          L10n.english.known('رقم الهاتف مطلوب'),
          'Phone number is required',
        );
        expect(
          L10n.english.error(
            StateError('اسم المستخدم أو كلمة المرور غير صحيحة.'),
          ),
          'Incorrect username or password.',
        );
        expect(
          L10n.english.message('memberRegistered936ee9', ['عضو أصلي']),
          contains('عضو أصلي'),
        );
      },
    );
  }

  testWidgets('English routes, dialogs, AR/EN switching and responsive states', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final captureKey = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => db),
          localAuthServiceProvider.overrideWith(
            (ref) => LocalAuthService(db, iterations: 1000),
          ),
        ],
        child: RepaintBoundary(key: captureKey, child: const TopGymApp()),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'locale.owner');
    await tester.enterText(fields.at(1), 'Locale Owner');
    await tester.enterText(fields.at(3), 'locale-isolated-password');
    await tester.tap(find.byKey(const ValueKey('bootstrap-security-ack')));
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    final branchContinue = find.byKey(const ValueKey('login-branch-continue'));
    if (branchContinue.evaluate().isNotEmpty) {
      await tester.tap(branchContinue);
      await tester.pumpAndSettle();
    }
    final englishButton = find.byKey(const ValueKey('header-language-en'));
    await tester.tap(
      englishButton.evaluate().isNotEmpty
          ? englishButton
          : find.byKey(const ValueKey('header-language-toggle')),
    );
    await tester.pumpAndSettle();
    final allowedData = <String>{
      for (final row in await db.select(db.membershipPlans).get()) row.nameAr,
      for (final row in await db.select(db.membershipTypes).get()) row.nameAr,
      for (final row in await db.select(db.branches).get()) row.name,
    };

    void checkEnglish(String context) {
      final remaining = <String>{};
      void check(String? text) {
        if (text == null) return;
        var value = text;
        final names = allowedData.toList()
          ..sort((a, b) => b.length.compareTo(a.length));
        for (final name in names) {
          value = value.replaceAll(name, '');
        }
        if (RegExp(r'[\u0621-\u064a]').hasMatch(value)) remaining.add(text);
      }

      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        check(text.data ?? text.textSpan?.toPlainText());
      }
      for (final text in tester.widgetList<SelectableText>(
        find.byType(SelectableText),
      )) {
        check(text.data);
      }
      for (final text in tester.widgetList<Tooltip>(find.byType(Tooltip))) {
        check(text.message);
      }
      for (final field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        check(field.decoration?.labelText);
        check(field.decoration?.hintText);
        check(field.decoration?.errorText);
      }
      expect(remaining, isEmpty, reason: context);
      expect(tester.takeException(), isNull, reason: context);
    }

    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(captureKey))
            .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory(
          'dist/.staging/settings-1.0.33-evidence/${native ? 'windows-l10n' : 'widgets-l10n'}',
        );
        await dir.create(recursive: true);
        await File(
          '${dir.path}/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    const routes = [
      'dashboard',
      'members',
      'attendance',
      'packages',
      'prices',
      'membership-types',
      'reports',
      'branches',
      'settings',
    ];
    for (final route in routes) {
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      final routeTab = find.byKey(ValueKey('workspace-tab-$route'));
      await tester.ensureVisible(routeTab);
      await tester.tap(routeTab);
      await tester.pumpAndSettle();
      checkEnglish(route);
      if (native) await capture('$route-en-1366');
      for (final size in [
        const Size(1920, 1080),
        const Size(1024, 768),
        const Size(600, 800),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        checkEnglish('$route $size');
        if (native && (route == 'settings' || route == 'reports')) {
          await capture('$route-en-${size.width.toInt()}');
        }
      }
    }
    tester.view.physicalSize = const Size(1366, 768);
    await tester.pumpAndSettle();
    final appearanceSection = find.byKey(
      const ValueKey('settings-section-appearance'),
    );
    await tester.ensureVisible(appearanceSection);
    await tester.tap(appearanceSection);
    await tester.pumpAndSettle();
    final modernBluePreset = find.byKey(
      const ValueKey('settings-preset-modernBlue'),
    );
    await tester.ensureVisible(modernBluePreset);
    await tester.tap(modernBluePreset);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-cancel')));
    await tester.pumpAndSettle();
    expect(
      find.text('Save settings'),
      findsOneWidget,
      reason: 'Cancel restores persisted settings, including header language',
    );
    await tester.tap(find.byKey(const ValueKey('settings-save')));
    await tester.pumpAndSettle();
    expect(
      (await SystemSettingsRepository(db).load()).locale,
      'en',
      reason:
          'Settings must not save a stale locale after changing the header language',
    );
    final reportsTab = find.byKey(const ValueKey('workspace-tab-reports'));
    await tester.ensureVisible(reportsTab);
    await tester.tap(reportsTab);
    await tester.pumpAndSettle();
    final customPeriod = find.text('Custom period');
    await tester.ensureVisible(customPeriod);
    await tester.tap(customPeriod);
    await tester.pumpAndSettle();
    final picker = find.byKey(const ValueKey('compact-date-range-dialog'));
    expect(tester.getSize(picker).width, lessThanOrEqualTo(560));
    expect(tester.getSize(picker).height, lessThanOrEqualTo(620));
    checkEnglish('custom date range');
    if (native) await capture('custom-period-en');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    final membersTab = find.byKey(const ValueKey('workspace-tab-members'));
    await tester.ensureVisible(membersTab);
    await tester.tap(membersTab);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add member'));
    await tester.pumpAndSettle();
    checkEnglish('registration');
    await tester.tap(find.text('Save member & membership'));
    await tester.pumpAndSettle();
    checkEnglish('registration validation errors');
    expect(find.text('Member name is required'), findsOneWidget);
    final settingsContainer = ProviderScope.containerOf(
      tester.element(find.byType(TopGymApp)),
    );
    final savedSettings = settingsContainer.read(systemSettingsProvider);
    settingsContainer
        .read(systemSettingsProvider.notifier)
        .preview(savedSettings.copyWith(locale: 'ar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الاسم الكامل'), findsWidgets);
    expect(
      find.text('Member name is required'),
      findsNothing,
      reason: 'Already visible validation errors follow the new locale',
    );
    settingsContainer
        .read(systemSettingsProvider.notifier)
        .preview(savedSettings);
    await tester.pumpAndSettle();
    checkEnglish('open registration updates immediately after locale change');
    if (native) await capture('add-member-en');
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    final owner = await db.select(db.localStaffAccounts).getSingle();
    final clock = BusinessClock();
    final now = clock.nowUtc();
    final day = clock.cairoDate(now);
    final registered = await GymRepository(db, actorId: owner.id)
        .registerMember(
          actor: owner.id,
          name: 'عضو أصلي',
          phone: '01012345678',
          registrationDate: day,
          planCode: 'gym_only',
          membershipTypeCode: 'monthly',
          startDate: day,
          now: now,
          initialPaymentMinor: 10000,
          paymentMethod: PaymentMethod.cash,
          collectedAt: now,
        );
    allowedData.add('عضو أصلي');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TopGymApp)),
    );
    container.invalidate(memberSummariesProvider);
    await tester.pumpAndSettle();
    final details = find.byKey(Key('member-details-${registered.memberId}'));
    await tester.ensureVisible(details);
    await tester.tap(details);
    await tester.pumpAndSettle();
    for (final tab in [
      'profile',
      'subscriptions',
      'finance',
      'freezes',
      'attendance',
      'qr',
    ]) {
      await tester.tap(find.byKey(ValueKey('member-detail-tab-$tab')));
      await tester.pumpAndSettle();
      checkEnglish('member details: $tab');
      if (native) await capture('member-details-$tab-en');
    }
    for (final action in [
      'Renewal',
      'Freeze',
      'Financial adjustment',
      'Payment',
      'Edit',
    ]) {
      await tester.tap(find.text(action).first);
      await tester.pumpAndSettle();
      if (action == 'Payment') {
        await tester.tap(find.text('جيم').last);
        await tester.pumpAndSettle();
      }
      checkEnglish('member action: $action');
      if (native) {
        await capture('member-action-${action.replaceAll(' ', '-')}-en');
      }
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();
    final pending = await db.select(db.syncOutbox).get();
    await tester.tap(find.byKey(const ValueKey('header-sync-status')));
    await tester.pumpAndSettle();
    checkEnglish('sync diagnostics');
    await tester.tap(find.text('Close').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-toggle')));
    await tester.pumpAndSettle();
    checkEnglish('dark theme');
    await tester.tap(find.byKey(const ValueKey('header-language-ar')));
    await tester.pumpAndSettle();
    expect(find.text('إضافة عضو'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('header-language-en')));
    await tester.pumpAndSettle();
    expect(find.text('Add member'), findsOneWidget);
    expect((await SystemSettingsRepository(db).load()).locale, 'en');
    expect(await db.select(db.syncOutbox).get(), pending);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
