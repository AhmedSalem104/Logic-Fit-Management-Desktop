import 'package:printing/printing.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/navigation_service.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/services/logic_fit_print_service.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/sessions/data/sessions_repository.dart';
import 'package:top_gym_app/features/sessions/presentation/sessions_screen.dart';
import 'package:top_gym_app/features/sessions/presentation/session_components.dart';
import 'package:top_gym_app/features/sessions/presentation/session_dialogs.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';
import 'test_fonts.dart';

void main() => registerSessionUiTests();
void registerSessionUiTests({bool native = false}) {
  setUpAll(loadTopGymTestFonts);
  testWidgets(
    'Sessions Windows workflow: default, anonymous receipt, filters, responsive, persistence',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1366, 768);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dir = Directory.systemTemp.createTempSync('logic-fit-sessions-ui-');
      final db = AppDatabase.forTesting(
        NativeDatabase(File('${dir.path}/ui.sqlite')),
      );
      final capture = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            localAuthServiceProvider.overrideWith(
              (ref) => LocalAuthService(db, iterations: 1000),
            ),
          ],
          child: RepaintBoundary(key: capture, child: const TopGymApp()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('login-brand-logo')), findsOneWidget);
      await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(capture))
            .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final folder = Directory(
          'dist/.evidence/sessions-ui-1.0.35/${native ? 'windows' : 'widgets'}',
        );
        await folder.create(recursive: true);
        await File(
          '${folder.path}/login-logo.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'sessions.ui');
      await tester.enterText(fields.at(1), 'Sessions UI');
      await tester.enterText(fields.at(3), 'isolated-session-password');
      await tester.tap(find.byKey(const ValueKey('bootstrap-security-ack')));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      final branchContinue = find.byKey(
        const ValueKey('login-branch-continue'),
      );
      if (branchContinue.evaluate().isNotEmpty) {
        await tester.tap(branchContinue);
        await tester.pumpAndSettle();
      }
      expect(
        find.byKey(const ValueKey('dashboard-add-session')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('dashboard-add-session')));
      await tester.pumpAndSettle();
      expect(find.byType(QuickSessionDialog), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('session-submit')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byIcon(Icons.close).last);
      await tester.pumpAndSettle();
      final user = await db.select(db.localStaffAccounts).getSingle();
      final repo = SessionsRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: user.id,
      );
      final plans = await db.select(db.membershipPlans).get();
      await repo.savePrice(
        planId: plans[0].id,
        priceMinor: 5000,
        active: true,
        makeDefault: true,
      );
      await repo.savePrice(
        planId: plans[1].id,
        priceMinor: 7500,
        active: true,
        makeDefault: false,
      );
      final unpricedPlanId = await GymRepository(db).createPackage(
        actor: user.id,
        code: 'sessions_widget_unpriced',
        nameAr: 'باقة اختبار دون سعر حصة',
      );
      final registrationGuide = AssistantWorkflowRuntime.session
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (workflow) => workflow.id == 'session.registration',
          ),
        );
      addTearDown(registrationGuide.cancel);
      Future<void> shot(String name) async {
        await tester.runAsync(() async {
          final img = await tester
              .renderObject<RenderRepaintBoundary>(find.byKey(capture))
              .toImage();
          final png = await img.toByteData(format: ui.ImageByteFormat.png);
          final folder = Directory(
            'dist/.evidence/sessions-ui-1.0.35/${native ? 'windows' : 'widgets'}',
          );
          await folder.create(recursive: true);
          await File(
            '${folder.path}/$name.png',
          ).writeAsBytes(png!.buffer.asUint8List());
          img.dispose();
        });
      }

      await tester.tap(find.byKey(const ValueKey('dashboard-add-session')));
      await tester.pumpAndSettle();
      expect(registrationGuide.step?.targetId, 'session.form.price');
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('session-amount')))
            .controller!
            .text,
        '50.00',
      );
      await shot('quick-session-ar');
      tester.view.physicalSize = const Size(600, 768);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot('quick-session-600');
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('session-package')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(plans[1].nameAr).last);
      await tester.pumpAndSettle();
      expect(registrationGuide.advanceEducationalStep(), isTrue);
      await tester.pump();
      expect(registrationGuide.step?.targetId, 'session.form.amount');
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('session-amount')))
            .controller!
            .text,
        '75.00',
      );
      await tester.enterText(
        find.byKey(const ValueKey('session-amount')),
        '75.01',
      );
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('session-amount')),
        '75.00',
      );
      await tester.pump();
      expect(registrationGuide.step?.targetId, 'session.form.visitor');
      expect(registrationGuide.advanceEducationalStep(), isTrue);
      await tester.pump();
      expect(registrationGuide.step?.targetId, 'session.form.visit');
      expect(registrationGuide.advanceEducationalStep(), isTrue);
      await tester.pump();
      expect(registrationGuide.step?.targetId, 'session.form.save');
      expect(registrationGuide.completed, isFalse);
      await tester.tap(find.byKey(const ValueKey('session-submit')));
      await tester.pumpAndSettle();
      expect(registrationGuide.completed, isTrue);
      expect(find.byType(QuickSessionDialog), findsNothing);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(await db.select(db.singleSessions).get(), hasLength(1));
      expect(await db.select(db.payments).get(), hasLength(1));
      expect(await db.select(db.members).get(), isEmpty);
      final nav = find.byKey(const ValueKey('workspace-tab-sessions'));
      await tester.ensureVisible(nav);
      await tester.tap(nav);
      await tester.pumpAndSettle();
      final quickCreate = find.byKey(const ValueKey('sidebar-quick-create'));
      await tester.ensureVisible(quickCreate);
      await tester.tap(quickCreate);
      await tester.pumpAndSettle();
      final configureSessionPrice = find.text('إعداد سعر الحصة');
      expect(configureSessionPrice, findsOneWidget);
      await tester.tap(configureSessionPrice);
      await tester.pumpAndSettle();
      final guideSession = AssistantWorkflowRuntime.session;
      expect(guideSession.step?.targetId, 'sessions.price.list');
      final sessionEditTarget = GuideTargetRegistry.instance.find(
        'sessions.price.edit:${plans[0].id}',
        AppRouteId.sessions,
      );
      expect(sessionEditTarget, isNotNull);
      expect(sessionEditTarget!.explanationAr, isNotEmpty);
      expect(sessionEditTarget.explanationEn, isNotEmpty);
      expect(find.text('أسعار الحصص'), findsOneWidget);
      await tester.tap(
        find.byTooltip(L10n.arabic.message('sessionPrice')).first,
      );
      await tester.pumpAndSettle();
      expect(guideSession.step?.targetId, 'sessions.price.amount');
      for (final targetId in [
        'sessions.price.close',
        'sessions.price.amount',
        'sessions.price.active',
        'sessions.price.default',
        'sessions.price.cancel',
        'sessions.price.save',
      ]) {
        final target = GuideTargetRegistry.instance.find(
          targetId,
          AppRouteId.sessions,
        );
        expect(target, isNotNull, reason: 'Missing target $targetId');
        expect(
          target!.explanationAr,
          isNotEmpty,
          reason: 'Missing Arabic $targetId',
        );
        expect(
          target.explanationEn,
          isNotEmpty,
          reason: 'Missing English $targetId',
        );
      }
      final activeValueBeforeExplanation = tester
          .widget<SwitchListTile>(find.byType(SwitchListTile))
          .value;
      guideSession.pause();
      await tester.pump();
      GuideTargetRegistry.instance.setExplainMode(true);
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('guide-target-sessions.price.active')),
      );
      await tester.pump();
      expect(
        GuideTargetRegistry.instance.explainMode,
        isFalse,
        reason: 'The selected field explanation should exit Explain Mode.',
      );
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        activeValueBeforeExplanation,
        reason: 'Explain Mode must not toggle the session-price state.',
      );
      guideSession.resume();
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('sessions-price-amount')),
        '60.00',
      );
      await tester.pump();
      expect(guideSession.step?.targetId, 'sessions.price.active');
      guideSession.advanceEducationalStep();
      await tester.pump();
      expect(guideSession.step?.targetId, 'sessions.price.default');
      guideSession.advanceEducationalStep();
      await tester.pump();
      expect(guideSession.step?.targetId, 'sessions.price.save');
      final saveTargetRect = tester.getRect(
        find.byKey(const ValueKey('sessions-price-save')),
      );
      final coachmarkFinder = find.byKey(
        const ValueKey('guided-coachmark-card'),
      );
      expect(coachmarkFinder, findsWidgets);
      for (var index = 0; index < coachmarkFinder.evaluate().length; index++) {
        expect(
          tester.getRect(coachmarkFinder.at(index)).overlaps(saveTargetRect),
          isFalse,
          reason: 'The guide card must not cover its Save target.',
        );
      }
      expect(
        find.byKey(const ValueKey('logic-fit-assistant-dialog')),
        findsOneWidget,
        reason: 'Explain Element should open the contextual explanation.',
      );
      await tester.tap(find.byKey(const ValueKey('assistant-close-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sessions-price-save')));
      await tester.pumpAndSettle();
      expect(guideSession.completed, isTrue);
      expect((await db.select(db.singleSessions).getSingle()).priceMinor, 7500);

      final quickCreateForPriceCreation = find.byKey(
        const ValueKey('sidebar-quick-create'),
      );
      await tester.ensureVisible(quickCreateForPriceCreation);
      await tester.tap(quickCreateForPriceCreation);
      await tester.pumpAndSettle();
      await tester.tap(find.text('إعداد سعر الحصة'));
      await tester.pumpAndSettle();
      final createPriceGuide = AssistantWorkflowRuntime.session;
      expect(createPriceGuide.step?.targetId, 'sessions.price.list');
      await tester.tap(
        find.byKey(ValueKey('sessions-price-edit-$unpricedPlanId')),
      );
      await tester.pumpAndSettle();
      expect(createPriceGuide.step?.targetId, 'sessions.price.amount');
      await tester.enterText(
        find.byKey(const Key('sessions-price-amount')),
        '42.00',
      );
      await tester.pump();
      expect(createPriceGuide.step?.targetId, 'sessions.price.active');
      expect(createPriceGuide.advanceEducationalStep(), isTrue);
      await tester.pump();
      expect(createPriceGuide.step?.targetId, 'sessions.price.default');
      expect(createPriceGuide.advanceEducationalStep(), isTrue);
      await tester.pump();
      expect(createPriceGuide.step?.targetId, 'sessions.price.save');
      await tester.tap(find.byKey(const ValueKey('sessions-price-save')));
      await tester.pumpAndSettle();
      expect(createPriceGuide.completed, isTrue);
      final createdPrice = (await repo.prices()).singleWhere(
        (row) => row['plan_id'] == unpricedPlanId,
      );
      expect(createdPrice['price_minor'], 4200);
      expect(createdPrice['is_active'], 1);

      for (final size in [
        const Size(1920, 1080),
        const Size(1366, 768),
        const Size(1024, 768),
        const Size(600, 768),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'prices $size');
        await shot('prices-${size.width.toInt()}');
      }
      await tester.tap(find.text('سجل الحصص'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot('history-600');
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot('history-1366');
      await tester.tap(find.byKey(const ValueKey('header-language-en')));
      await tester.pumpAndSettle();
      expect(find.text('Sessions management'), findsWidgets);
      await shot('history-en');
      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot('history-dark');
      if (native) {
        final info = await tester.runAsync(
          () => Printing.info().timeout(const Duration(seconds: 15)),
        );
        expect(info?.canPrint, isTrue);
        await tester.tap(find.byKey(const ValueKey('report-print')));
        var ready = false;
        for (var i = 0; i < 75; i++) {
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
          reason: 'Actual Windows PDF rasterization and printing capability',
        );
        final preview = tester.state<PdfPreviewState>(find.byType(PdfPreview));
        await tester.runAsync(
          () => precacheImage(
            preview.previewWidget.currentState!.pages.first.image,
            preview.context,
          ).timeout(const Duration(seconds: 15)),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await shot('pdf-preview');
        await tester.tap(
          find.byTooltip(L10n.english.message('closePreview03f658')),
        );
        await tester.pumpAndSettle();
      }
      final report = await GymRepository(db, actorId: user.id).readReport(
        const GymReportFilter(kind: GymReportKind.sessions),
        actor: user.id,
        exportAll: true,
      );
      await tester.runAsync(() async {
        for (final locale in ['ar', 'en']) {
          final bytes = await const LogicFitPrintService().buildReportPdf(
            report: report,
            settings: const SystemSettings().copyWith(locale: locale),
          );
          await File(
            'dist/.evidence/sessions-ui-1.0.35/report-$locale.pdf',
          ).writeAsBytes(bytes);
        }
      });
      final savedSession = await db.select(db.singleSessions).getSingle();
      final row = find.byKey(ValueKey('report-row-${savedSession.id}'));
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(
        find.widgetWithText(TextButton, L10n.english.message('sessionCancel')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField),
        'Test refund physically confirmed',
      );
      await tester.tap(
        find.widgetWithText(
          FilledButton,
          L10n.english.message('sessionCancel'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(await db.select(db.refunds).get(), hasLength(1));
      expect((await db.select(db.refunds).getSingle()).amountMinor, 7500);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
      final reopened = AppDatabase.forTesting(
        NativeDatabase(File('${dir.path}/ui.sqlite')),
      );
      expect(
        await reopened.select(reopened.singleSessions).get(),
        hasLength(1),
      );
      expect(await reopened.select(reopened.payments).get(), hasLength(1));
      await reopened.close();
    },
  );

  testWidgets(
    'session price controls require the explicit effective permission',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final owner = await LocalAuthService(db, iterations: 1000)
          .createFirstOwner(
            username: 'session-permission-test',
            displayName: 'Session Permission Test',
            password: 'isolated-session-password',
          );
      final planId = await GymRepository(db).createPackage(
        actor: owner.id,
        code: 'session_permission_test',
        nameAr: 'Permission test package',
      );
      final repository = SessionsRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      );
      await repository.savePrice(
        planId: planId,
        priceMinor: 5000,
        active: true,
        makeDefault: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            sessionsRepositoryProvider.overrideWith((ref) => repository),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SessionsScreen(
                actorId: owner.id,
                // The caller has sessions.create but not session-price management.
                permissions: const {AppPermissionCatalog.sessionsCreate},
                isActive: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(ValueKey('sessions-price-edit-$planId')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
    },
  );

  testWidgets(
    'initial assistant session-price selection highlights the exact row',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final owner = await LocalAuthService(db, iterations: 1000)
          .createFirstOwner(
            username: 'session-exact-selection',
            displayName: 'Session Exact Selection',
            password: 'isolated-session-password',
          );
      final planId = await GymRepository(db).createPackage(
        actor: owner.id,
        code: 'session_exact_selection',
        nameAr: 'Exact assistant price package',
      );
      final repository = SessionsRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      );
      await repository.savePrice(
        planId: planId,
        priceMinor: 5000,
        active: true,
        makeDefault: false,
      );
      final price = (await repository.prices()).single;
      final priceId = price['price_id']! as String;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            sessionsRepositoryProvider.overrideWith((ref) => repository),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SessionsScreen(
                actorId: owner.id,
                permissions: owner.permissionCodes,
                assistantRecordSelection: AssistantRecordSelection(
                  id: priceId,
                  entityType: 'sessionPrice',
                  requestId: 801,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final exactPriceCard = find.ancestor(
        of: find.text('Exact assistant price package'),
        matching: find.byType(SessionPanel),
      );
      expect(exactPriceCard, findsOneWidget);
      expect(tester.widget<SessionPanel>(exactPriceCard).highlight, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
