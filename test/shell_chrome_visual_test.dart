import 'dart:ui' show PointerDeviceKind;
import 'dart:ui' as ui;
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

import 'test_fonts.dart';

void main() => registerShellChromeTests();

void registerShellChromeTests({
  bool native = false,
  String evidenceRoot = 'dist/.staging/shell-1.0.32-evidence',
  bool captureSettings = false,
}) {
  setUpAll(loadTopGymTestFonts);

  testWidgets('captures shell header and sidebar at desktop widths', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1920, 1080);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final captureKey = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          businessClockProvider.overrideWith((ref) => _FixedBusinessClock()),
          localAuthServiceProvider.overrideWith(
            (ref) => LocalAuthService(database, iterations: 1000),
          ),
        ],
        child: RepaintBoundary(key: captureKey, child: const TopGymApp()),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'chrome.alpha');
    await tester.enterText(fields.at(1), 'Chrome Test');
    await tester.enterText(fields.at(3), 'chrome-test-passphrase-01');
    await tester.tap(find.byKey(const ValueKey('bootstrap-security-ack')));
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    final branchContinue = find.byKey(const ValueKey('login-branch-continue'));
    if (branchContinue.evaluate().isNotEmpty) {
      await tester.tap(branchContinue);
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('app-shell-layout')), findsOneWidget);
    // Native Windows can start in system dark mode. Capture a known light
    // baseline before exercising the transition to dark later in this test.
    if (Theme.of(
          tester.element(find.byKey(const ValueKey('theme-toggle'))),
        ).brightness ==
        Brightness.dark) {
      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      if (!native) {
        await expectLater(
          find.byKey(const ValueKey('app-shell-layout')),
          matchesGoldenFile('goldens/header-sidebar/after/$name.png'),
        );
      }
      await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(captureKey))
            .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory(
          '$evidenceRoot/${native ? 'windows' : 'widgets'}',
        );
        await directory.create(recursive: true);
        await File(
          '${directory.path}/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    // Locale changes retain the authenticated account and selected branch.
    await tester.tap(find.byKey(const ValueKey('header-language-en')));
    await tester.pumpAndSettle();
    expect(
      Directionality.of(
        tester.element(find.byKey(const ValueKey('top-workspace-header'))),
      ),
      TextDirection.ltr,
    );
    expect(find.byKey(const ValueKey('active-branch-picker')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('header-language-ar')));
    await tester.pumpAndSettle();
    expect(
      Directionality.of(
        tester.element(find.byKey(const ValueKey('top-workspace-header'))),
      ),
      TextDirection.rtl,
    );

    await tester.tap(find.byKey(const ValueKey('header-sync-status')));
    await tester.pumpAndSettle();
    expect(find.text('حالة المزامنة'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'إغلاق'));
    await tester.pumpAndSettle();

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(24, 100));

    for (final size in [
      const Size(1920, 1080),
      const Size(1366, 768),
      const Size(1024, 768),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      await mouse.moveTo(Offset(24, size.height / 2));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 280));
      expect(
        tester.getSize(find.byKey(const ValueKey('sidebar-brand-logo'))).width,
        TopGymShellMetrics.sidebarCollapsedLogoSize,
      );
      _expectShellAlignment(tester, size);
      await capture('${size.width.toInt()}x${size.height.toInt()}-collapsed');

      if (size.width < 1050) {
        await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
      } else {
        await mouse.moveTo(Offset(size.width - 24, 100));
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pump(const Duration(milliseconds: 280));
      }
      await tester.pumpAndSettle();
      expect(
        tester
            .getSize(find.byKey(const ValueKey('primary-sidebar-width')))
            .width,
        270,
        reason: 'Expanded sidebar at $size',
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('sidebar-brand-logo'))).width,
        TopGymShellMetrics.sidebarLogoSize,
      );
      _expectShellAlignment(tester, size);
      await capture('${size.width.toInt()}x${size.height.toInt()}-expanded');
      expect(tester.takeException(), isNull, reason: 'Layout at $size');
      if (size.width >= 1050) {
        await mouse.moveTo(const Offset(24, 100));
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pump(const Duration(milliseconds: 280));
        await tester.pumpAndSettle();
      }
    }

    tester.view.physicalSize = const Size(1366, 768);
    await mouse.moveTo(const Offset(24, 100));
    await tester.pumpAndSettle();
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
      final destination = find.byKey(ValueKey('workspace-tab-$route'));
      await tester.ensureVisible(destination);
      await tester.tap(destination);
      await tester.pumpAndSettle();
      for (final id in routes) {
        expect(
          tester
              .widget<Semantics>(find.byKey(ValueKey('sidebar-semantic-$id')))
              .properties
              .selected,
          id == route,
        );
      }
      _expectShellAlignment(tester, const Size(1366, 768));
      expect(find.byTooltip('Chrome Test'), findsOneWidget);
      if (native) await capture('route-$route-expanded');
      if (captureSettings && route == 'reports') {
        await tester.tap(find.text('فترة مخصصة'));
        await tester.pumpAndSettle();
        final picker = find.byKey(const ValueKey('compact-date-range-dialog'));
        expect(tester.getSize(picker).width, lessThanOrEqualTo(560));
        expect(tester.getSize(picker).height, lessThanOrEqualTo(620));
        expect(tester.takeException(), isNull);
        if (native) await capture('reports-custom-period');
        final labels = MaterialLocalizations.of(tester.element(picker));
        await tester.tap(find.text(labels.saveButtonLabel));
        await tester.pumpAndSettle();
        expect(picker, findsNothing);
      }
      expect(
        tester
            .getSize(find.byKey(const ValueKey('primary-sidebar-width')))
            .width,
        270,
      );
      await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
      await tester.pumpAndSettle();
      expect(
        tester
            .getSize(find.byKey(const ValueKey('primary-sidebar-width')))
            .width,
        72,
      );
      _expectShellAlignment(tester, const Size(1366, 768));
      expect(tester.takeException(), isNull, reason: 'Collapsed route $route');
      if (native) await capture('route-$route-collapsed');
      await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Expanded route $route');
    }
    if (captureSettings) {
      await tester.tap(find.byKey(const ValueKey('workspace-tab-settings')));
      for (final brightness in [Brightness.light, Brightness.dark]) {
        if (Theme.of(
              tester.element(find.byKey(const ValueKey('theme-toggle'))),
            ).brightness !=
            brightness) {
          await tester.tap(find.byKey(const ValueKey('theme-toggle')));
        }
        for (final size in [
          const Size(1920, 1080),
          const Size(1366, 768),
          const Size(1024, 768),
          const Size(600, 800),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('settings-group-appearance-presets')),
            findsOneWidget,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'Settings $size $brightness',
          );
          if (native) {
            await capture('settings-${size.width.toInt()}-${brightness.name}');
          }
        }
      }
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await tester.pumpAndSettle();
    }
    final dashboardTab = find.byKey(const ValueKey('workspace-tab-dashboard'));
    await tester.ensureVisible(dashboardTab);
    await tester.tap(dashboardTab);
    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();

    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    _expectShellAlignment(tester, const Size(1024, 768));
    expect(
      tester.getSize(find.byKey(const ValueKey('top-workspace-header'))).height,
      greaterThan(TopGymShellMetrics.appBarHeight),
      reason: 'The shell header must grow with accessible text scaling.',
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('theme-toggle')));
    await tester.pumpAndSettle();
    expect(
      Theme.of(
        tester.element(find.byKey(const ValueKey('theme-toggle'))),
      ).brightness,
      Brightness.dark,
    );
    _expectShellAlignment(tester, const Size(1024, 768));
    expect(tester.takeException(), isNull);
    await capture('1024-dark-large-text');
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    for (final width in [600.0, 400.0]) {
      tester.view.physicalSize = Size(width, 850);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('active-branch-picker')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await capture('${width.toInt()}-compact-dark');
    }
    debugDefaultTargetPlatformOverride = null;
  });
}

class _FixedBusinessClock extends BusinessClock {
  @override
  DateTime nowUtc() => DateTime.utc(2026, 11, 24, 12);
}

void _expectShellAlignment(WidgetTester tester, Size size) {
  final header = tester.getRect(
    find.byKey(const ValueKey('top-workspace-header')),
  );
  final sidebarHeader = tester.getRect(
    find.byKey(const ValueKey('sidebar-brand-header')),
  );
  expect(header.top, closeTo(sidebarHeader.top, .1), reason: 'Top at $size');
  expect(
    header.bottom,
    closeTo(sidebarHeader.bottom, .1),
    reason: 'Header separator alignment at $size',
  );
  for (final key in [
    const ValueKey('header-refresh-button'),
    const ValueKey('theme-toggle'),
    const ValueKey('sign-out-button'),
    const ValueKey('header-sync-status'),
  ]) {
    expect(
      tester.getRect(find.byKey(key)).center.dy,
      closeTo(header.center.dy - .5, .1),
      reason: '$key is vertically centered at $size',
    );
  }
  final branch = tester.getRect(
    find.byKey(const ValueKey('active-branch-picker')),
  );
  final status = tester.getRect(
    find.byKey(const ValueKey('header-sync-status')),
  );
  final actions = tester.getRect(
    find.byKey(const ValueKey('header-utilities')),
  );
  expect(
    branch.left,
    greaterThan(status.right),
    reason: 'Branch occupies the RTL leading zone',
  );
  expect(
    actions.right,
    lessThan(status.left),
    reason: 'Utilities occupy the opposite zone',
  );
  if (header.width > 1000) {
    expect(
      status.center.dx,
      closeTo(header.center.dx, .5),
      reason: 'Sync is centered in the workspace',
    );
  }
}
