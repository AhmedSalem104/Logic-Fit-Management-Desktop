import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' show Tristate;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/catalog_screens.dart';
import 'package:top_gym_app/app/members_screen.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/features/settings/presentation/system_settings_screen.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:top_gym_app/domain/app_brand.dart';
import 'package:top_gym_app/features/branches/data/branch_repository.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'test_fonts.dart';

void main() {
  setUpAll(loadTopGymTestFonts);

  testWidgets('dashboard shell has a responsive collapsible RTL sidebar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          businessClockProvider.overrideWith((ref) => _FixedBusinessClock()),
          localAuthServiceProvider.overrideWith(
            (ref) => LocalAuthService(database, iterations: 1000),
          ),
        ],
        child: const TopGymApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppBrand.name), findsOneWidget);
    expect(find.text('TOP GYM'), findsNothing);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'owner.alpha');
    await tester.enterText(fields.at(1), 'Owner Alpha');
    await tester.enterText(
      find.byKey(const ValueKey('first-owner-phone')),
      '01012345678',
    );
    await tester.enterText(fields.at(3), 'alpha-long-passphrase-01');
    await tester.tap(find.byKey(const ValueKey('bootstrap-security-ack')));
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('top-workspace-header')), findsOneWidget);
    final bootstrapOwner = await database
        .select(database.localStaffAccounts)
        .getSingle();
    expect(bootstrapOwner.phone, '01012345678');
    expect(find.byKey(const ValueKey('primary-sidebar')), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byKey(const ValueKey('sidebar-wave-layer')), findsOneWidget);
    expect(find.byKey(const ValueKey('sidebar-brand-logo')), findsOneWidget);
    expect(find.text('العضويات النشطة'), findsNothing);
    expect(
      find.byKey(const ValueKey('workspace-tab-subscriptions')),
      findsNothing,
    );
    expect(
      tester
          .getSemantics(
            find.byKey(const ValueKey('sidebar-semantic-dashboard')),
          )
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    expect(find.byKey(const ValueKey('page-title-dashboard')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('page-title-dashboard')))
          .style
          ?.color,
      const Color(0xFFE59500),
    );
    final sidebarRect = tester.getRect(
      find.byKey(const ValueKey('primary-sidebar')),
    );
    final headerRect = tester.getRect(
      find.byKey(const ValueKey('top-workspace-header')),
    );
    expect(sidebarRect.top, 0);
    expect(sidebarRect.height, 1000);
    expect(headerRect.right, closeTo(sidebarRect.left, .5));
    for (final id in [
      'dashboard',
      'members',
      'attendance',
      'packages',
      'prices',
      'membership-types',
      'reports',
      'branches',
      'settings',
    ]) {
      expect(find.byKey(ValueKey('workspace-tab-$id')), findsOneWidget);
    }

    for (final id in [
      'dashboard-primary-members',
      'dashboard-primary-active-members',
      'dashboard-primary-expiring',
      'dashboard-primary-occupancy',
      'dashboard-primary-visits',
      'dashboard-primary-collections',
      'dashboard-summary-membership',
      'dashboard-financial-overview',
      'dashboard-collection-analytics',
      'dashboard-attendance-subscription-analytics',
      'dashboard-sales-analytics',
      'dashboard-operational-monitoring',
      'dashboard-recent-activity',
      'dashboard-chart-collections',
      'dashboard-chart-membership-plans',
      'dashboard-chart-subscriptions',
      'dashboard-chart-membership-types',
      'dashboard-chart-attendance',
      'dashboard-chart-payment-methods',
      'dashboard-period-metric-0',
      'dashboard-period-metric-1',
      'dashboard-period-metric-2',
      'dashboard-period-metric-3',
      'dashboard-period-metric-4',
      'dashboard-period-metric-5',
      'dashboard-attendance-period-summary',
    ]) {
      expect(find.byKey(ValueKey(id)), findsOneWidget);
    }

    expect(
      tester.getSize(find.byKey(const ValueKey('primary-sidebar-width'))).width,
      72,
      reason: 'The sidebar starts collapsed until hovered or pinned.',
    );
    await tester.tap(find.text('هذه السنة'));
    await tester.pumpAndSettle();
    final yearlyRange = tester.widget<Text>(
      find.byKey(const ValueKey('dashboard-period-range')),
    );
    expect(yearlyRange.data, contains('01/01/2026'));
    expect(yearlyRange.data, contains('2026'));
    await expectLater(
      find.byKey(const ValueKey('primary-sidebar')),
      matchesGoldenFile('goldens/sidebar-collapsed.png'),
    );

    await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('primary-sidebar-width'))).width,
      270,
    );
    await expectLater(
      find.byKey(const ValueKey('primary-sidebar')),
      matchesGoldenFile('goldens/sidebar-expanded.png'),
    );
    await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('primary-sidebar-width'))).width,
      72,
    );

    await tester.tap(find.byKey(const ValueKey('workspace-tab-members')));
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('sidebar-semantic-members')))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    expect(
      tester
          .getSemantics(
            find.byKey(const ValueKey('sidebar-semantic-dashboard')),
          )
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isFalse,
    );
    expect(find.byType(MembersScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('members-list-toolbar')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('workspace-tab-attendance')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('attendance-member-lookup')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('workspace-tab-packages')));
    await tester.pumpAndSettle();
    expect(find.byType(PackagesManagementScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('packages-list-toolbar')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('workspace-tab-prices')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(const ValueKey('primary-sidebar')),
      matchesGoldenFile('goldens/sidebar-prices-active.png'),
    );
    expect(find.byType(PricingManagementScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('prices-list-toolbar')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('page-title-prices')))
          .style
          ?.color,
      const Color(0xFFE59500),
    );

    await tester.tap(
      find.byKey(const ValueKey('workspace-tab-membership-types')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MembershipTypesManagementScreen), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('page-title-membership-types')),
          )
          .style
          ?.color,
      const Color(0xFFE59500),
    );
    expect(
      find.byKey(const ValueKey('membership-types-list-toolbar')),
      findsOneWidget,
    );

    tester.view.physicalSize = const Size(1366, 768);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('workspace-tab-settings')),
    );
    await tester.tap(find.byKey(const ValueKey('workspace-tab-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(SystemSettingsScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('page-title-settings')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-section-appearance')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-sidebar-color')).last);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider).first, const Offset(52, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    final settings = ProviderScope.containerOf(
      tester.element(find.byKey(const ValueKey('page-title-settings'))),
    ).read(systemSettingsProvider);
    final sidebarDecoration =
        tester
                .widget<Container>(
                  find.byKey(const ValueKey('primary-sidebar-width')),
                )
                .decoration
            as BoxDecoration;
    expect(sidebarDecoration.gradient, isA<LinearGradient>());
    final sidebarGradient = sidebarDecoration.gradient! as LinearGradient;
    expect(
      sidebarGradient.colors[1],
      Color(settings.sidebarColor),
      reason: 'The configured identity color remains the sidebar midtone.',
    );

    for (final size in [
      const Size(1920, 1080),
      const Size(1366, 768),
      const Size(1024, 768),
      const Size(600, 768),
      const Size(520, 850),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Layout at $size');
    }
  });

  testWidgets('branch and section edits keep the authenticated shell open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          businessClockProvider.overrideWith((ref) => _FixedBusinessClock()),
          localAuthServiceProvider.overrideWith(
            (ref) => LocalAuthService(database, iterations: 10),
          ),
        ],
        child: const TopGymApp(),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'owner.branch-regression');
    await tester.enterText(fields.at(1), 'Branch Owner');
    await tester.enterText(fields.at(3), 'branch-regression-pass');
    await tester.tap(find.byKey(const ValueKey('bootstrap-security-ack')));
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('top-workspace-header')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('workspace-tab-settings')),
    );
    await tester.tap(find.byKey(const ValueKey('workspace-tab-settings')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-section-branches')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('active-branch-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('branch-picker-manage')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('branches-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('page-title-branches')), findsOneWidget);
    expect(find.byType(SystemSettingsScreen), findsNothing);
    final branchContainer = ProviderScope.containerOf(
      tester.element(find.byKey(const ValueKey('branches-page'))),
    );
    expect(
      branchContainer.read(branchSessionProvider).activeBranchId,
      BranchBootstrap.mainId,
    );
    await tester.tap(find.byType(ExpansionTile).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('top-workspace-header')), findsOneWidget);
    expect(find.byTooltip('Branch Owner'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byKey(const Key('branch-form-dialog')),
            matching: find.byType(TextFormField),
          )
          .first,
      'TOP GYM Main Branch Updated',
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('branch-form-dialog')),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('top-workspace-header')), findsOneWidget);
    expect(find.byTooltip('Branch Owner'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(
      (await (database.select(
        database.branches,
      )..where((row) => row.code.equals('MAIN'))).getSingle()).name,
      'TOP GYM Main Branch Updated',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('staff chooses only an assigned branch after authentication', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final auth = LocalAuthService(database, iterations: 10);
    final owner = await auth.createFirstOwner(
      username: 'owner.branches',
      displayName: 'Branch Owner',
      password: 'owner-long-passphrase',
    );
    final repository = BranchRepository(database);
    final northId = await repository.createBranch(
      actorId: owner.id,
      code: 'NORTH',
      name: 'North Branch',
    );
    final staff = await auth.provisionStaff(
      actor: owner,
      username: 'staff.north',
      displayName: 'North Staff',
      password: 'staff-long-passphrase',
      role: StaffRole.staff,
    );
    await repository.assignUser(
      actorId: owner.id,
      userId: staff.id,
      branchId: northId,
      preferred: true,
    );
    await repository.revokeUser(
      actorId: owner.id,
      userId: staff.id,
      branchId: BranchBootstrap.mainId,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          localAuthServiceProvider.overrideWith((ref) => auth),
        ],
        child: const TopGymApp(),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'staff.north');
    await tester.enterText(fields.at(1), 'staff-long-passphrase');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('top-workspace-header')), findsOneWidget);
    expect(find.text('North Branch'), findsOneWidget);
    expect(find.byKey(ValueKey('login-branch-option-$northId')), findsNothing);
    expect(find.byKey(const ValueKey('login-branch-continue')), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const ValueKey('top-workspace-header'))),
    );
    expect(container.read(staffSessionProvider)?.id, staff.id);

    // A root/gate rebuild while local settings or database initialization is
    // refreshed must not silently send the authenticated employee to login.
    container.invalidate(databaseInitializationProvider);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('top-workspace-header')), findsOneWidget);
    expect(find.text('North Branch'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('workspace-tab-branches')),
    );
    await tester.tap(find.byKey(const ValueKey('workspace-tab-branches')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('branches-page')), findsOneWidget);
    expect(find.text('إضافة فرع'), findsNothing);
    expect(find.byTooltip('تعديل بيانات الفرع'), findsNothing);
    expect(find.text('TOP GYM — الفرع الرئيسي'), findsNothing);
    expect(container.read(branchSessionProvider).activeBranchId, northId);
    for (final size in [
      const Size(1024, 768),
      const Size(600, 768),
      const Size(480, 700),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Branches at $size');
    }

    await tester.tap(find.byKey(const ValueKey('sign-out-button')));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل دخول الموظفين'), findsOneWidget);
    expect(container.read(staffSessionProvider), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed login returns to a usable form without a stuck spinner', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final auth = LocalAuthService(database, iterations: 10);
    await auth.createFirstOwner(
      username: 'owner.login-test',
      displayName: 'Login Test Owner',
      password: 'correct-long-passphrase',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          localAuthServiceProvider.overrideWith((ref) => auth),
        ],
        child: const TopGymApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'owner.login-test',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'wrong-long-passphrase',
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('login-error-message')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-progress-message')), findsNothing);
    expect(find.byKey(const ValueKey('top-workspace-header')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('short existing-account passwords reach local verification', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final auth = LocalAuthService(database, iterations: 10);
    await auth.createFirstOwner(
      username: 'owner.legacy-test',
      displayName: 'Legacy Test Owner',
      password: 'current-long-passphrase',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          localAuthServiceProvider.overrideWith((ref) => auth),
        ],
        child: const TopGymApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'owner.legacy-test',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'short');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    final account = await database
        .select(database.localStaffAccounts)
        .getSingle();
    expect(account.failedAttempts, 1);
    expect(find.byKey(const ValueKey('login-error-message')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-progress-message')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'successful login replaces the login wait with workspace preparation',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final auth = LocalAuthService(database, iterations: 10);
      await auth.createFirstOwner(
        username: 'owner.workspace-loading',
        displayName: 'Workspace Loading Owner',
        password: 'correct-long-passphrase',
      );
      final releaseBranchLookup = Completer<void>();
      final branchLookupStarted = Completer<void>();
      final branchRepository = _GatedBranchRepository(
        database,
        release: releaseBranchLookup,
        started: branchLookupStarted,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => database),
            branchRepositoryProvider.overrideWith((ref) => branchRepository),
            localAuthServiceProvider.overrideWith((ref) => auth),
          ],
          child: const TopGymApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('staff-login-username')),
        'owner.workspace-loading',
      );
      await tester.enterText(
        find.byKey(const ValueKey('staff-login-password')),
        'correct-long-passphrase',
      );
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        find.byKey(const ValueKey('post-login-loading-screen')),
        findsOneWidget,
        reason: 'The login form is covered as soon as sign-in starts.',
      );
      final enteringFade = tester.renderObject<RenderAnimatedOpacity>(
        find.byKey(const ValueKey('post-login-loading-fade')),
      );
      expect(enteringFade.opacity.value, greaterThan(0));
      expect(enteringFade.opacity.value, lessThan(1));

      for (
        var frame = 0;
        frame < 80 && !branchLookupStarted.isCompleted;
        frame++
      ) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(branchLookupStarted.isCompleted, isTrue);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey('post-login-loading-screen')),
        findsOneWidget,
      );
      expect(
        tester
            .renderObject<RenderAnimatedOpacity>(
              find.byKey(const ValueKey('post-login-loading-fade')),
            )
            .opacity
            .value,
        1,
        reason:
            'The loading surface finishes fading in while branch data loads.',
      );

      releaseBranchLookup.complete();
      for (
        var frame = 0;
        frame < 40 &&
            find
                .byKey(const ValueKey('top-workspace-header'))
                .evaluate()
                .isEmpty;
        frame++
      ) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(
        find.byKey(const ValueKey('top-workspace-header')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 360));
      await tester.pump(const Duration(milliseconds: 100));
      final exitingFade = tester.renderObject<RenderAnimatedOpacity>(
        find.byKey(const ValueKey('post-login-loading-fade')),
      );
      expect(exitingFade.opacity.value, greaterThan(0));
      expect(exitingFade.opacity.value, lessThan(1));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('staff-login-username')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

class _GatedBranchRepository extends BranchRepository {
  _GatedBranchRepository(
    super.db, {
    required this.release,
    required this.started,
  });

  final Completer<void> release;
  final Completer<void> started;

  @override
  Future<List<Branche>> listForUser(String userId) async {
    if (!started.isCompleted) started.complete();
    await release.future;
    return super.listForUser(userId);
  }
}

class _FixedBusinessClock extends BusinessClock {
  @override
  DateTime nowUtc() => DateTime.utc(2026, 11, 24, 12);
}
