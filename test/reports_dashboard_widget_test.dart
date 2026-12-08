import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printing/printing.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';
import 'package:top_gym_app/features/settings/data/system_settings_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'test_fonts.dart';

class _ReportClock extends BusinessClock {
  @override
  DateTime nowUtc() => DateTime.utc(2026, 11, 25, 10, 17);
}

void main() => registerReportsDashboardTests();

void registerReportsDashboardTests({bool native = false}) {
  setUpAll(loadTopGymTestFonts);
  testWidgets(
    'independent reports, filters, dashboard period isolation and responsive screenshots',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1366, 768);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.seedApprovedPlans();
      final auth = LocalAuthService(db, iterations: 1000);
      final owner = await auth.createFirstOwner(
        username: 'report.owner',
        displayName: 'مالك الاختبار',
        password: 'report-test-passphrase',
      );
      const settings = SystemSettings(
        primaryColor: 0xff4338ca,
        themePreset: ThemePreset.premiumPurple,
        themeMode: 'light',
      );
      await SystemSettingsRepository(
        db,
      ).save(actorId: owner.id, settings: settings);
      final clock = _ReportClock(), now = _ReportClock().nowUtc();
      final day = clock.cairoDate(now);
      final repo = GymRepository(db);
      for (var i = 0; i < 6; i++) {
        final r = await repo.registerMember(
          actor: owner.id,
          name: 'عضو اختبار ${i + 1}',
          phone: '0100000000$i',
          registrationDate: day,
          planCode: i.isEven ? 'gym_only' : 'gym_cardio',
          membershipTypeCode: i == 0 ? 'half_month' : 'monthly',
          startDate: day,
          now: now,
          initialPaymentMinor: 10000,
          paymentMethod: i.isEven ? PaymentMethod.cash : PaymentMethod.transfer,
          collectedAt: now,
        );
        if (i < 3) {
          await repo.checkIn(
            memberId: r.memberId,
            instant: now,
            businessDate: day,
            actor: owner.id,
            authorizedOverride: false,
          );
        }
      }
      final countBefore = (await db.select(db.syncOutbox).get()).length;
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => db),
          businessClockProvider.overrideWith((ref) => clock),
          localAuthServiceProvider.overrideWith((ref) => auth),
        ],
      );
      final root = GlobalKey();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        container.dispose();
        await db.close();
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: RepaintBoundary(key: root, child: const TopGymApp()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'report.owner');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'report-test-passphrase',
      );
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      final branchContinue = find.byKey(
        const ValueKey('login-branch-continue'),
      );
      if (branchContinue.evaluate().isNotEmpty) {
        await tester.tap(branchContinue);
        await tester.pumpAndSettle();
      }
      Future<void> capture(String name, {bool settle = true}) async {
        if (settle) await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: name);
        await tester.runAsync(() async {
          final image = await tester
              .renderObject<RenderRepaintBoundary>(find.byKey(root))
              .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory(
            'dist/.evidence/settings-dashboard-layout-1.0.65-20261201/${native ? 'windows' : 'widgets'}',
          );
          await dir.create(recursive: true);
          await File(
            '${dir.path}/$name.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      final beforeText = tester
          .widget<Text>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('dashboard-primary-visits')),
                  matching: find.byType(Text),
                )
                .at(1),
          )
          .data;
      await tester.tap(
        find.text('\u0647\u0630\u0647 \u0627\u0644\u0633\u0646\u0629'),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find
                  .descendant(
                    of: find.byKey(const ValueKey('dashboard-primary-visits')),
                    matching: find.byType(Text),
                  )
                  .at(1),
            )
            .data,
        beforeText,
      );
      await capture('dashboard-year');
      await tester.tap(
        find.text('\u0647\u0630\u0627 \u0627\u0644\u0634\u0647\u0631'),
      );
      await tester.pumpAndSettle();
      for (final size in [
        const Size(1920, 1080),
        const Size(1366, 768),
        const Size(1024, 768),
        const Size(600, 850),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await capture('dashboard-${size.width.toInt()}-light');
      }
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.text(
          '\u0623\u062d\u062f\u062b \u0627\u0644\u0645\u0642\u0628\u0648\u0636\u0627\u062a',
        ),
      );
      await capture('dashboard-follow-ups');
      expect(
        tester
            .widget<SingleChildScrollView>(
              find.byKey(const ValueKey('dashboard-scroll')),
            )
            .padding,
        const EdgeInsets.only(top: 16, bottom: 20),
      );
      final sectionOrder = [
        'dashboard-financial-overview',
        'dashboard-collection-analytics',
        'dashboard-attendance-subscription-analytics',
        'dashboard-sales-analytics',
        'dashboard-operational-monitoring',
        'dashboard-recent-activity',
      ].map((id) => tester.getTopLeft(find.byKey(ValueKey(id))).dy).toList();
      for (var index = 1; index < sectionOrder.length; index++) {
        expect(sectionOrder[index], greaterThan(sectionOrder[index - 1]));
      }
      expect(
        find.byKey(const ValueKey('dashboard-quick-actions')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('dashboard-today-heading')),
        findsOneWidget,
      );
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('dashboard-quick-actions')))
            .dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('dashboard-today-heading')))
              .dy,
        ),
      );
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('dashboard-today-heading')))
            .dy,
        lessThan(
          tester
              .getTopLeft(
                find.byKey(const ValueKey('dashboard-primary-members')),
              )
              .dy,
        ),
      );
      final recentCollections = find.byKey(
        const ValueKey('dashboard-collections-list'),
      );
      expect(recentCollections, findsOneWidget);
      expect(tester.getSize(recentCollections).height, 5 * 64);
      Scrollable.of(
        tester.element(find.text('أحدث المقبوضات')),
      ).position.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await capture('dashboard-1366-dark');
      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await tester.pumpAndSettle();
      final reportsTab = find.byKey(const ValueKey('workspace-tab-reports'));
      await tester.ensureVisible(reportsTab);
      await tester.tap(reportsTab);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reports-title')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dashboard-primary-visits')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('report-search')), findsOneWidget);
      for (final kind in GymReportKind.values) {
        final tab = find.descendant(
          of: find.byKey(const ValueKey('report-tabs')),
          matching: find.text(kind.title),
        );
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('تعذر تحميل التقرير'),
          findsNothing,
          reason: kind.name,
        );
        expect(tester.takeException(), isNull, reason: kind.name);
        if (kind == GymReportKind.collections ||
            kind == GymReportKind.attendance) {
          await capture('report-${kind.name}');
        }
      }
      final members = find.descendant(
        of: find.byKey(const ValueKey('report-tabs')),
        matching: find.text('الأعضاء'),
      );
      await tester.ensureVisible(members);
      await tester.tap(members);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('report-search')),
        '01000000001',
      );
      await tester.pump(const Duration(milliseconds: 510));
      await tester.pumpAndSettle();
      const resultWord = '\u0646\u062a\u064a\u062c\u0629';
      final resultLabels = tester
          .widgetList<Text>(find.byType(Text))
          .map((widget) => widget.data)
          .whereType<String>()
          .map(
            (label) => label.replaceAll('\u2066', '').replaceAll('\u2069', ''),
          )
          .where((label) => label.contains(resultWord));
      expect(resultLabels, contains('1 $resultWord'));
      await tester.enterText(find.byKey(const ValueKey('report-search')), '');
      await tester.pump(const Duration(milliseconds: 510));
      await tester.pumpAndSettle();
      for (final size in [
        const Size(1920, 1080),
        const Size(1366, 768),
        const Size(1024, 768),
        const Size(600, 850),
      ]) {
        tester.view.physicalSize = size;
        await capture('reports-${size.width.toInt()}-light');
      }
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await capture('reports-1366-dark');
      if (native) {
        final printingInfo = await tester.runAsync(
          () => Printing.info().timeout(const Duration(seconds: 15)),
        );
        expect(printingInfo?.canPrint, isTrue);
        expect(printingInfo?.canRaster, isTrue);
        debugPrint('Native printing capabilities verified.');
        await tester.tap(find.byKey(const ValueKey('report-print')));
        // Native PDF rendering runs asynchronously; wait for its concrete pages,
        // not global frame quiescence (the preview has its own repaint timers).
        var ready = false;
        for (var attempt = 0; attempt < 75; attempt++) {
          await tester.pump(const Duration(milliseconds: 200));
          if (find.byType(PdfPreview).evaluate().isNotEmpty) {
            final state = tester.state<PdfPreviewState>(
              find.byType(PdfPreview),
            );
            ready =
                state.info?.canPrint == true &&
                (state.previewWidget.currentState?.pages.isNotEmpty ?? false);
            if (ready) break;
          }
        }
        expect(
          ready,
          isTrue,
          reason:
              'Windows must rasterize an actual PDF page and expose printing.',
        );
        expect(find.byType(PdfPreview), findsOneWidget);
        debugPrint('Native PDF page rasterized.');
        final previewState = tester.state<PdfPreviewState>(
          find.byType(PdfPreview),
        );
        final previewImage =
            previewState.previewWidget.currentState!.pages.first.image;
        await tester.runAsync(
          () => precacheImage(
            previewImage,
            previewState.context,
          ).timeout(const Duration(seconds: 15)),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await capture('report-print-preview', settle: false);
        await tester.tap(find.byTooltip('إغلاق المعاينة'));
        await tester.pumpAndSettle();
      }
      expect((await db.select(db.syncOutbox).get()).length, countBefore);
    },
  );
}
