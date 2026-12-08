import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_conversation_store.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/app/widgets/assistant_workspace.dart';
import 'package:top_gym_app/app/widgets/workspace_sidebar.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/users_access/data/users_access_repository.dart';
import 'package:top_gym_app/domain/app_brand.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/l10n/generated/app_localizations.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('profile shell motion and assistant interactions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    L10n.configure('en');

    final framesByStage = <String, List<Map<String, int>>>{};
    var activeStage = 'initialization';
    void collectTimings(List<ui.FrameTiming> timings) {
      final samples = framesByStage.putIfAbsent(activeStage, () => []);
      for (final timing in timings) {
        samples.add({
          'vsyncOverheadUs': timing.vsyncOverhead.inMicroseconds,
          'buildUs': timing.buildDuration.inMicroseconds,
          'rasterUs': timing.rasterDuration.inMicroseconds,
          'totalUs': timing.totalSpan.inMicroseconds,
        });
      }
    }

    WidgetsBinding.instance.addTimingsCallback(collectTimings);
    addTearDown(
      () => WidgetsBinding.instance.removeTimingsCallback(collectTimings),
    );
    Future<void> measureStage(
      String name,
      Future<void> Function(String stage) action,
    ) async {
      await _measure(name, action);
      // FrameTiming callbacks may be delivered in batches after a frame. Keep
      // the previous stage active until its pending callbacks have drained.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }

    final workflowSession = GuidedWorkflowSession();
    addTearDown(workflowSession.dispose);
    final secretStore = _MemorySecretValueStore();
    final conversationStore = AssistantConversationStore(
      secretValues: secretStore,
    );
    final pageProbe = _PageBuildProbe();
    AppRouteId activeRoute = AppRouteId.dashboard;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: buildTopGymTheme(Brightness.light),
        home: StatefulBuilder(
          builder: (context, setState) => WorkspaceSidebarHost(
            key: const ValueKey('profile-sidebar-host'),
            clubName: AppBrand.name,
            sidebarColor: 0xff17212f,
            primaryColor: 0xff2563eb,
            secondaryColor: 0xff059669,
            activeRoute: activeRoute,
            onSelect: (navigationKey) {
              final destination = AppRouteRegistry.routes.firstWhere(
                (route) => route.sidebarKey == navigationKey,
              );
              setState(() => activeRoute = destination.id);
            },
            permissions: AppPermissionCatalog.allCodes,
            userId: 'profile-measurement-user',
            workspaceId: 'isolated-profile-fixture',
            workflowSession: workflowSession,
            conversationStore: conversationStore,
            child: _ProfilePage(
              key: ValueKey('profile-page-${activeRoute.name}'),
              route: activeRoute,
              probe: pageProbe,
            ),
          ),
        ),
      ),
    );
    await _pumpFrames(tester, 75);
    expect(find.byKey(const ValueKey('primary-sidebar')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('global-assistant-launcher')),
      findsOneWidget,
    );

    final initialPageBuilds = pageProbe.buildCount;
    final memoryAtStart = ProcessInfo.currentRss;

    await measureStage('sidebar_pin_expand_collapse', (stage) async {
      activeStage = stage;
      await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
      await _pumpFrames(tester, 24);
      await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
      await _pumpFrames(tester, 24);
    });

    final buildsBeforeHover = pageProbe.buildCount;
    final hover = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await hover.addPointer(location: const Offset(20, 120));
    await measureStage('sidebar_hover_expand_collapse', (stage) async {
      activeStage = stage;
      await hover.moveTo(const Offset(20, 120));
      await _pumpFrames(tester, 8);
      await hover.moveTo(const Offset(20, 120));
      await _pumpFrames(tester, 22);
      await hover.moveTo(const Offset(600, 160));
      await _pumpFrames(tester, 34);
    });
    await hover.removePointer();
    expect(
      pageProbe.buildCount,
      buildsBeforeHover,
      reason: 'Temporary sidebar hover must not rebuild workspace content.',
    );
    final buildsAfterHover = pageProbe.buildCount;

    await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
    await _pumpFrames(tester, 24);
    await measureStage('route_navigation', (stage) async {
      activeStage = stage;
      for (final route in [
        AppRouteId.members,
        AppRouteId.reports,
        AppRouteId.dashboard,
      ]) {
        final item = find.byKey(ValueKey('workspace-tab-${route.name}'));
        await tester.ensureVisible(item);
        await tester.tap(item);
        await _pumpFrames(tester, 22);
      }
    });

    await measureStage('command_palette_open_search_close', (stage) async {
      activeStage = stage;
      await tester.tap(find.byKey(const ValueKey('sidebar-command-search')));
      await _pumpFrames(tester, 22);
      await tester.enterText(
        find.byKey(const ValueKey('assistant-search-input')),
        'reports',
      );
      await tester.pump(const Duration(milliseconds: 280));
      await _pumpFrames(tester, 16);
      await tester.tap(find.byTooltip('Close'));
      await _pumpFrames(tester, 22);
    });

    await measureStage('assistant_open_close', (stage) async {
      activeStage = stage;
      await tester.tap(find.byKey(const ValueKey('sidebar-assistant-entry')));
      await _pumpFrames(tester, 22);
      expect(
        find.byKey(const ValueKey('logic-fit-assistant-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close'));
      await _pumpFrames(tester, 22);
    });

    await tester.tap(find.byKey(const ValueKey('sidebar-assistant-entry')));
    await _pumpFrames(tester, 22);
    for (var index = 0; index < 12; index++) {
      await tester.tap(find.byTooltip('Explain current screen'));
      await _pumpFrames(tester, 2);
    }
    await measureStage('assistant_chat_scroll', (stage) async {
      activeStage = stage;
      final conversation = find.byKey(const ValueKey('assistant-conversation'));
      await tester.drag(conversation, const Offset(0, -560));
      await _pumpFrames(tester, 18);
      await tester.drag(conversation, const Offset(0, 520));
      await _pumpFrames(tester, 18);
    });
    await tester.tap(find.byTooltip('Close'));
    await _pumpFrames(tester, 22);

    final profileWorkflow = GuidedWorkflowDefinition(
      id: 'profile.measurement.guide',
      titleAr: 'Ù‚ÙŠØ§Ø³ Ø§Ù„Ø­Ø±ÙƒØ©',
      titleEn: 'Motion measurement guide',
      requiredPermission: AppPermissionCatalog.dashboard,
      steps: const [
        GuidedWorkflowStep(
          id: 'highlight',
          route: AppRouteId.dashboard,
          titleAr: 'Ù‚ÙŠØ§Ø³',
          titleEn: 'Measure',
          instructionAr: 'Ù‚ÙŠØ§Ø³ Ø§Ù„Ø­Ø±ÙƒØ©.',
          instructionEn: 'Profile the guide spotlight.',
          targetId: 'profile.motion.target',
        ),
      ],
    );
    await measureStage('guided_spotlight_show_hide', (stage) async {
      activeStage = stage;
      workflowSession.start(profileWorkflow);
      await _pumpFrames(tester, 24);
      expect(
        find.byKey(const ValueKey('profile-guide-target')),
        findsOneWidget,
      );
      workflowSession.cancel();
      await _pumpFrames(tester, 24);
    });

    await measureStage('launcher_attention_cycle', (stage) async {
      activeStage = stage;
      // The launcher animates briefly, then rests for four seconds. Advance a
      // fixed interval rather than using pumpAndSettle on a recurring animation.
      await _pumpFrames(tester, 315);
    });

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    final memoryAtEnd = ProcessInfo.currentRss;
    final report = <String, Object?>{
      'capturedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'mode': 'Flutter Profile via flutter drive --profile -d windows',
      'device': 'Windows desktop, 1920x1080 logical pixels, DPR 1',
      'fixture':
          'WorkspaceSidebarHost with real sidebar, command palette, assistant, guide overlay, and isolated synthetic content; no production DB opened',
      'memoryRssBytesAtStart': memoryAtStart,
      'memoryRssBytesAtEnd': memoryAtEnd,
      'pageBuildCountAfterInitialization': initialPageBuilds,
      'pageBuildCountAfterHover': buildsAfterHover,
      'pageBuildsDuringHover': buildsAfterHover - buildsBeforeHover,
      'pageBuildCountAfterNavigationAndInteractions': pageProbe.buildCount,
      'stages': {
        for (final entry in framesByStage.entries)
          entry.key: _summarize(entry.value),
      },
    };
    // Intentionally printed as a single line so the driver output is durable
    // and can be copied to the project evidence after the Profile run.
    // ignore: avoid_print
    print('LOGIC_FIT_PROFILE_JSON:${jsonEncode(report)}');
    expect(pageProbe.buildCount, greaterThan(initialPageBuilds));
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile actual dashboard and global member record search', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    L10n.configure('en');

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final localAuth = LocalAuthService(database, iterations: 1000);
    final owner = await localAuth.createFirstOwner(
      username: 'profile.owner',
      displayName: 'Profile Measurement Owner',
      password: 'profile-measurement-passphrase',
      phone: '01023456780',
    );
    final mainBranch = await database.select(database.branches).getSingle();
    final repository = GymRepository(database);
    for (var index = 0; index < 50; index++) {
      await repository.createMember(
        actor: owner.id,
        memberCode: 'PROFILE-LOAD-${index.toString().padLeft(3, '0')}',
        name: 'Profile Load Member $index',
        phone: '010${index.toString().padLeft(8, '0')}',
        createdAt: DateTime.now().toUtc(),
      );
    }
    final profileStaff = await localAuth.provisionStaff(
      actor: owner,
      username: 'profile.member-search',
      displayName: 'Profile Member Search',
      password: 'profile-member-search-passphrase',
      role: StaffRole.staff,
      branchIds: [mainBranch.id],
      preferredBranchId: mainBranch.id,
    );
    await UsersAccessRepository(database).savePermissions(
      actorId: owner.id,
      targetUserId: profileStaff.id,
      allowedCodes: {
        AppPermissionCatalog.dashboard,
        AppPermissionCatalog.membersView,
        AppPermissionCatalog.reportsView,
      },
    );
    final memberSearchSession = await localAuth.authenticate(
      username: profileStaff.username,
      password: 'profile-member-search-passphrase',
    );
    ProviderContainer? container;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container?.dispose();
      await database.close();
    });

    final stageFrames = <String, List<Map<String, int>>>{};
    final allActualAppFrames = <ui.FrameTiming>[];
    var activeStage = 'actual_app_initialization';
    int? recordSearchLatencyMs;
    int? recordSearchServiceLatencyMs;
    int? recordSelectionLatencyMs;
    void collectTimings(List<ui.FrameTiming> timings) {
      allActualAppFrames.addAll(timings);
      final samples = stageFrames.putIfAbsent(activeStage, () => []);
      for (final timing in timings) {
        samples.add({
          'vsyncOverheadUs': timing.vsyncOverhead.inMicroseconds,
          'buildUs': timing.buildDuration.inMicroseconds,
          'rasterUs': timing.rasterDuration.inMicroseconds,
          'totalUs': timing.totalSpan.inMicroseconds,
        });
      }
    }

    WidgetsBinding.instance.addTimingsCallback(collectTimings);
    addTearDown(
      () => WidgetsBinding.instance.removeTimingsCallback(collectTimings),
    );
    Future<void> measureStage(
      String name,
      Future<void> Function(String stage) action,
    ) async {
      await _measure(name, action);
      // FrameTiming callbacks may be delivered in batches after a frame. Keep
      // the previous stage active until its pending callbacks have drained.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }

    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => database),
        localAuthServiceProvider.overrideWith((ref) => localAuth),
      ],
    );
    await container.read(databaseInitializationProvider.future);
    await container
        .read(branchSessionProvider.notifier)
        .loadForUser(memberSearchSession.id);
    container
        .read(staffSessionProvider.notifier)
        .establish(memberSearchSession);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const TopGymApp()),
    );
    await _pumpFrames(tester, 40);
    expect(find.byKey(const ValueKey('app-shell-layout')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('dashboard-chart-collections')),
      findsOneWidget,
    );

    const uniqueMemberName = 'Profile Search Member';
    final memberId = await GymRepository(database).createMember(
      actor: owner.id,
      memberCode: 'PROFILE-SEARCH-001',
      name: uniqueMemberName,
      phone: '01023456789',
      createdAt: DateTime.now().toUtc(),
    );
    final authorizedMemberQuery = await repository.readReport(
      GymReportFilter(
        kind: GymReportKind.members,
        search: uniqueMemberName,
        pageSize: 10,
      ),
      actor: memberSearchSession.id,
    );
    expect(authorizedMemberQuery.rows.map((row) => row.id), contains(memberId));

    await measureStage('actual_dashboard_chart_render_scroll', (stage) async {
      activeStage = stage;
      final chart = find.byKey(const ValueKey('dashboard-chart-collections'));
      final dashboardScroll = find
          .ancestor(of: chart, matching: find.byType(SingleChildScrollView))
          .first;
      await tester.ensureVisible(chart);
      await _pumpFrames(tester, 32);
      await tester.drag(dashboardScroll, const Offset(0, -360));
      await _pumpFrames(tester, 28);
      await tester.drag(dashboardScroll, const Offset(0, 360));
      await _pumpFrames(tester, 24);
    });

    for (final routeId in ['members', 'reports', 'dashboard']) {
      await measureStage('actual_route_$routeId', (stage) async {
        activeStage = stage;
        Future<void> navigate() async {
          await tester.tap(find.byKey(ValueKey('workspace-tab-$routeId')));
          await _pumpFrames(tester, 24);
        }

        if (routeId == 'reports' || routeId == 'dashboard') {
          // Capture a VM timeline alongside FrameTiming so DevTools can
          // separate Dart/UI work from framework and engine scheduling.
          debugProfileBuildsEnabledUserWidgets = true;
          try {
            await binding.traceAction(
              navigate,
              reportKey: 'timeline_actual_route_$routeId',
            );
          } finally {
            debugProfileBuildsEnabledUserWidgets = false;
          }
        } else {
          await navigate();
        }
      });
    }

    await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
    await _pumpFrames(tester, 24);
    late Finder matchingRecord;
    await measureStage('actual_global_record_search', (stage) async {
      activeStage = stage;
      await tester.tap(find.byKey(const ValueKey('sidebar-command-search')));
      await _pumpFrames(tester, 20);
      final assistantInputFinder = find.byKey(
        const ValueKey('assistant-search-input'),
      );
      await tester.tap(assistantInputFinder);
      await tester.pump();
      final inputWidget = tester.widget<TextField>(assistantInputFinder);
      inputWidget.controller!.value = TextEditingValue(
        text: uniqueMemberName,
        selection: TextSelection.collapsed(offset: uniqueMemberName.length),
      );
      inputWidget.onChanged?.call(uniqueMemberName);
      await tester.pump(const Duration(milliseconds: 280));
      final searchStopwatch = Stopwatch()..start();
      for (var attempt = 0; attempt < 50; attempt++) {
        if (find
            .byKey(const ValueKey('assistant-record-results'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      searchStopwatch.stop();
      recordSearchLatencyMs = searchStopwatch.elapsedMilliseconds;
      final assistantDialog = tester.widget<AssistantWorkspaceDialog>(
        find.byType(AssistantWorkspaceDialog),
      );
      final assistantInput = tester.widget<TextField>(
        find.byKey(const ValueKey('assistant-search-input')),
      );
      final serviceStopwatch = Stopwatch()..start();
      final directUiSearch = await assistantDialog.recordSearch!(
        assistantInput.controller!.text,
      );
      serviceStopwatch.stop();
      recordSearchServiceLatencyMs = serviceStopwatch.elapsedMilliseconds;
      // ignore: avoid_print
      print(
        'PROFILE_RECORD_SEARCH_DIAGNOSTICS:${jsonEncode({'busy': find.byKey(const ValueKey('assistant-record-search-loading')).evaluate().isNotEmpty, 'failed': find.byKey(const ValueKey('assistant-record-search-error')).evaluate().isNotEmpty, 'inputMounted': find.byKey(const ValueKey('assistant-search-input')).evaluate().isNotEmpty, 'commandMode': assistantDialog.commandMode, 'callbackConfigured': assistantDialog.recordSearch != null, 'inputText': assistantInput.controller!.text, 'directResultIds': directUiSearch.map((result) => result.id).toList(), 'permissionCodes': memberSearchSession.permissionCodes.toList()})}',
      );
      expect(assistantDialog.commandMode, isTrue);
      expect(assistantDialog.recordSearch, isNotNull);
      expect(assistantInput.controller!.text, uniqueMemberName);
      expect(directUiSearch.map((result) => result.id), contains(memberId));
      await _pumpFrames(tester, 10);
      expect(
        find.byKey(const ValueKey('assistant-record-results')),
        findsOneWidget,
      );
      matchingRecord = find.byKey(
        ValueKey('assistant-record-members-$memberId'),
      );
      expect(matchingRecord, findsOneWidget);
      expect(
        find.descendant(
          of: matchingRecord,
          matching: find.text(uniqueMemberName),
        ),
        findsOneWidget,
      );
    });

    await measureStage('actual_record_selection_navigation', (stage) async {
      activeStage = stage;
      Future<void> selectRecord() async {
        final selectionStopwatch = Stopwatch()..start();
        await tester.tap(matchingRecord);
        for (var attempt = 0; attempt < 50; attempt++) {
          if (find.text(uniqueMemberName).evaluate().isNotEmpty &&
              find
                  .byKey(const ValueKey('page-title-members'))
                  .evaluate()
                  .isNotEmpty) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        selectionStopwatch.stop();
        recordSelectionLatencyMs = selectionStopwatch.elapsedMilliseconds;
        expect(
          find.byKey(const ValueKey('page-title-members')),
          findsOneWidget,
        );
        expect(find.text(uniqueMemberName), findsWidgets);
        if (find.byType(Dialog).evaluate().isNotEmpty) {
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await _pumpFrames(tester, 20);
        }
      }

      debugProfileBuildsEnabledUserWidgets = true;
      try {
        await binding.traceAction(
          selectRecord,
          reportKey: 'timeline_exact_record_selection',
        );
      } finally {
        debugProfileBuildsEnabledUserWidgets = false;
      }
    });

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    final report = <String, Object?>{
      'capturedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'mode': 'Flutter Profile via flutter drive --profile -d windows',
      'fixture':
          'Actual TopGymApp shell, dashboard widgets, Reports/Members destinations, and AssistantRecordSearchService using in-memory SQLite; 50 synthetic members plus one exact-search member; report pages remain capped at the existing 25-row default.',
      'syntheticMemberRows': 50,
      'reportsDefaultPageSize': 25,
      'productionDatabaseOpened': false,
      'searchedRecordId': memberId,
      'recordSearchLatencyMs': recordSearchLatencyMs,
      'recordSearchServiceLatencyMs': recordSearchServiceLatencyMs,
      'recordSelectionLatencyMs': recordSelectionLatencyMs,
      'allActualAppInteractions': _summarize([
        for (final timing in allActualAppFrames)
          {
            'vsyncOverheadUs': timing.vsyncOverhead.inMicroseconds,
            'buildUs': timing.buildDuration.inMicroseconds,
            'rasterUs': timing.rasterDuration.inMicroseconds,
            'totalUs': timing.totalSpan.inMicroseconds,
          },
      ]),
      'stages': {
        for (final entry in stageFrames.entries)
          entry.key: _summarize(entry.value),
      },
    };
    // ignore: avoid_print
    print('LOGIC_FIT_ACTUAL_APP_PROFILE_JSON:${jsonEncode(report)}');
    expect(tester.takeException(), isNull);
  });
}

Map<String, Object?> _summarize(List<Map<String, int>> samples) {
  const frameBudgetUs = 16670;
  List<int> sorted(String key) =>
      samples.map((sample) => sample[key]!).toList()..sort();
  int percentile(List<int> values, double percentile) {
    if (values.isEmpty) return 0;
    return values[((values.length - 1) * percentile).round()];
  }

  final vsync = sorted('vsyncOverheadUs');
  final build = sorted('buildUs');
  final raster = sorted('rasterUs');
  final total = sorted('totalUs');
  final slowUi = build.where((duration) => duration > frameBudgetUs).length;
  final slowRaster = raster
      .where((duration) => duration > frameBudgetUs)
      .length;
  final slowTotal = total.where((duration) => duration > frameBudgetUs).length;
  return {
    'frames': samples.length,
    'frameBudgetUs': frameBudgetUs,
    'vsyncOverheadP50Us': percentile(vsync, .50),
    'vsyncOverheadP95Us': percentile(vsync, .95),
    'vsyncOverheadP99Us': percentile(vsync, .99),
    'buildP50Us': percentile(build, .50),
    'buildP95Us': percentile(build, .95),
    'buildP99Us': percentile(build, .99),
    'buildMaxUs': build.isEmpty ? 0 : build.last,
    'rasterP50Us': percentile(raster, .50),
    'rasterP95Us': percentile(raster, .95),
    'rasterP99Us': percentile(raster, .99),
    'rasterMaxUs': raster.isEmpty ? 0 : raster.last,
    'totalP50Us': percentile(total, .50),
    'totalP95Us': percentile(total, .95),
    'totalP99Us': percentile(total, .99),
    'totalMaxUs': total.isEmpty ? 0 : total.last,
    'framesOver16_67ms': slowTotal,
    'percentFramesOver16_67ms': samples.isEmpty
        ? 0
        : double.parse((slowTotal * 100 / samples.length).toStringAsFixed(2)),
    'uiBuildFramesOver16_67ms': slowUi,
    'rasterFramesOver16_67ms': slowRaster,
  };
}

Future<void> _pumpFrames(WidgetTester tester, int frames) async {
  for (var frame = 0; frame < frames; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _measure(
  String name,
  Future<void> Function(String stage) action,
) => action(name);

class _ProfilePage extends StatelessWidget {
  const _ProfilePage({required this.route, required this.probe, super.key});

  final AppRouteId route;
  final _PageBuildProbe probe;

  @override
  Widget build(BuildContext context) {
    probe.buildCount++;
    return Scaffold(
      body: CustomScrollView(
        key: ValueKey('profile-content-${route.name}'),
        slivers: [
          SliverAppBar(
            pinned: true,
            title: Text(AppRouteRegistry.of(route).label),
          ),
          SliverToBoxAdapter(
            child: GuideTarget(
              id: 'profile.motion.target',
              route: route,
              explanationEn: 'Synthetic stable target for guide frame timing.',
              explanationAr: 'Ø¹Ù†ØµØ± Ù‚ÙŠØ§Ø³ Ø«Ø§Ø¨Øª ØªØ¬Ø±ÙŠØ¨ÙŠ.',
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: FilledButton(
                  key: const ValueKey('profile-guide-target'),
                  onPressed: () {},
                  child: const Text('Guide target'),
                ),
              ),
            ),
          ),
          SliverList.builder(
            itemCount: route == AppRouteId.dashboard ? 240 : 80,
            itemBuilder: (context, index) => ListTile(
              dense: true,
              leading: const Icon(Icons.analytics_outlined),
              title: Text('${route.name} row ${index + 1}'),
              subtitle: Text('Stable synthetic profile row ${index + 1}'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PageBuildProbe {
  int buildCount = 0;
}

class _MemorySecretValueStore implements AssistantSecretValueStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
