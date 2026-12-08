import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/navigation/navigation_service.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/users_access/data/users_access_repository.dart';
import 'package:top_gym_app/features/users_access/presentation/users_access_screen.dart';
import 'package:top_gym_app/l10n/generated/app_localizations.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

import 'test_fonts.dart';

void main() {
  setUpAll(loadTopGymTestFonts);

  testWidgets('users access workspace fits desktop and narrow widths', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final auth = LocalAuthService(db, iterations: 1000);
    final owner = await auth.createFirstOwner(
      username: 'visual.owner',
      displayName: 'Visual Owner',
      password: 'owner-password-123',
    );

    for (final width in [1366.0, 1024.0, 600.0]) {
      tester.view.physicalSize = Size(width, 768);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            localAuthServiceProvider.overrideWith((ref) => auth),
            usersAccessRepositoryProvider.overrideWith(
              (ref) => UsersAccessRepository(db),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: buildTopGymTheme(Brightness.light),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: UsersAccessScreen(actor: owner, isActive: true),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('users-create-button')), findsOneWidget);
      expect(find.byKey(const ValueKey('users-tab-accounts')), findsOneWidget);
      expect(find.byKey(const ValueKey('users-tab-roles')), findsOneWidget);
      expect(find.byKey(const ValueKey('users-tab-audit')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'width=$width');
    }

    final permissionGuide = AssistantWorkflowRuntime.session;
    addTearDown(permissionGuide.cancel);
    permissionGuide.start(
      GuidedWorkflowRegistry.workflows.singleWhere(
        (item) => item.id == 'employee.permissions.update',
      ),
    );
    expect(
      GuideTargetRegistry.instance.find(
        'employee.permissions.tab',
        AppRouteId.usersAccess,
      ),
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('users-tab-roles')));
    await tester.pumpAndSettle();
    expect(permissionGuide.step?.targetId, 'employee.permissions.employee');
    final context = tester.element(find.byType(UsersAccessScreen));
    expect(
      find.text(AppLocalizations.of(context).userPermissionsTab),
      findsOneWidget,
    );
    final permissionTabLabel = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('users-tab-roles')),
        matching: find.text('صلاحيات المستخدم'),
      ),
    );
    expect(permissionTabLabel.style?.fontWeight, FontWeight.w700);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'owner creates and edits an employee through the local workflow',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final auth = LocalAuthService(db, iterations: 1000);
      final owner = await auth.createFirstOwner(
        username: 'admin.workflow',
        displayName: 'Admin Workflow',
        password: 'owner-password-123',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            localAuthServiceProvider.overrideWith((ref) => auth),
            usersAccessRepositoryProvider.overrideWith(
              (ref) => UsersAccessRepository(db),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: buildTopGymTheme(Brightness.light),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: UsersAccessScreen(actor: owner, isActive: true),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final workflow = GuidedWorkflowRegistry.workflows.singleWhere(
        (item) => item.id == 'employee.account.create',
      );
      final guide = AssistantWorkflowRuntime.session;
      addTearDown(guide.cancel);
      guide.start(workflow);
      await tester.tap(find.byKey(const ValueKey('users-create-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('user-photo-open')), findsOneWidget);
      expect(guide.step?.targetId, 'employee.account.name');
      expect(
        find.byKey(const ValueKey('guided-coachmark-card')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('user-form-name')),
        'Reception Staff',
      );
      await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
      await tester.pumpAndSettle();
      expect(guide.step?.targetId, 'employee.account.username');
      await tester.enterText(
        find.byKey(const ValueKey('user-form-username')),
        'reception.one',
      );
      await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
      await tester.pumpAndSettle();
      expect(guide.step?.targetId, 'employee.account.phone');
      await tester.enterText(
        find.byKey(const ValueKey('user-form-phone')),
        '01012345678',
      );
      await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
      await tester.pumpAndSettle();
      expect(guide.step?.targetId, 'employee.account.role');
      await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
      await tester.pumpAndSettle();
      expect(guide.step?.targetId, 'employee.account.branches');
      await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
      await tester.pumpAndSettle();
      expect(guide.step?.targetId, 'employee.account.password');
      await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
      await tester.pumpAndSettle();
      expect(guide.step?.targetId, 'employee.account.save');
      await tester.tap(find.byKey(const ValueKey('user-form-save')));
      await tester.pumpAndSettle();
      expect(guide.completed, isTrue);
      expect(
        find.byKey(const ValueKey('user-one-time-password')),
        findsOneWidget,
      );
      final temporaryPassword = tester
          .widget<SelectableText>(
            find.byKey(const ValueKey('user-one-time-password')),
          )
          .data!;
      await tester.tap(
        find.byKey(const ValueKey('user-one-time-password-close')),
      );
      await tester.pumpAndSettle();

      var account = await (db.select(
        db.localStaffAccounts,
      )..where((row) => row.username.equals('reception.one'))).getSingle();
      expect(account.displayName, 'Reception Staff');
      expect(account.phone, '01012345678');
      expect(account.mustChangePassword, isTrue);
      expect(account.passwordHash, isNot(temporaryPassword));

      final labels = AppLocalizations.of(
        tester.element(find.byType(UsersAccessScreen)),
      );
      final editGuide = AssistantWorkflowRuntime.session;
      editGuide.start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == 'employee.account.edit',
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('employee-account-search')),
        'reception.one',
      );
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pumpAndSettle();
      expect(editGuide.step?.targetId, 'employee.account.search');
      expect(editGuide.advanceEducationalStep(), isTrue);
      await tester.pumpAndSettle();
      expect(editGuide.step?.targetId, 'employee.account.edit');
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is GuideTarget && widget.id == 'employee.account.edit',
        ),
      );
      await tester.pumpAndSettle();
      expect(editGuide.step?.targetId, 'employee.account.role');
      expect(find.byKey(const ValueKey('user-photo-open')), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('user-form-name')))
            .controller
            ?.text,
        'Reception Staff',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('user-form-username')),
            )
            .enabled,
        isFalse,
      );
      await tester.enterText(
        find.byKey(const ValueKey('user-form-name')),
        'Reception Lead',
      );
      await tester.enterText(
        find.byKey(const ValueKey('user-form-phone')),
        '01099999999',
      );
      await tester.tap(find.byKey(const ValueKey('guided-coachmark-next')));
      await tester.pumpAndSettle();
      expect(editGuide.step?.targetId, 'employee.account.save');
      await tester.tap(find.byKey(const ValueKey('user-form-save')));
      await tester.pumpAndSettle();
      expect(editGuide.completed, isTrue);

      account = await (db.select(
        db.localStaffAccounts,
      )..where((row) => row.username.equals('reception.one'))).getSingle();
      expect(account.displayName, 'Reception Lead');
      expect(account.phone, '01099999999');
      expect(account.passwordHash, isNotEmpty);
      expect(account.mustChangePassword, isTrue);
      expect(
        await (db.select(
          db.auditLogs,
        )..where((row) => row.action.equals('user.account.update'))).get(),
        hasLength(1),
      );

      final passwordGuide = AssistantWorkflowRuntime.session;
      passwordGuide.start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == 'employee.account.password.reset',
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('employee-account-search')),
        'reception.one',
      );
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pumpAndSettle();
      expect(passwordGuide.advanceEducationalStep(), isTrue);
      await tester.pumpAndSettle();
      expect(passwordGuide.step?.targetId, 'employee.account.row.actions');
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is GuideTarget &&
              widget.id == 'employee.account.row.actions',
        ),
      );
      await tester.pumpAndSettle();
      expect(passwordGuide.step?.targetId, 'employee.password.reset.action');
      await tester.tap(find.text(labels.resetPasswordAction));
      await tester.pumpAndSettle();
      expect(passwordGuide.completed, isTrue);
      expect(
        find.byKey(const ValueKey('user-one-time-password')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('user-one-time-password-close')),
      );
      await tester.pumpAndSettle();

      final statusGuide = AssistantWorkflowRuntime.session;
      statusGuide.start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == 'employee.account.status',
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('employee-account-search')),
        'reception.one',
      );
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pumpAndSettle();
      expect(statusGuide.advanceEducationalStep(), isTrue);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is GuideTarget &&
              widget.id == 'employee.account.row.actions',
        ),
      );
      await tester.pumpAndSettle();
      expect(statusGuide.step?.targetId, 'employee.account.status.action');
      await tester.tap(find.text(labels.disableAccount));
      await tester.pumpAndSettle();
      expect(statusGuide.step?.targetId, 'employee.account.status.confirm');
      await tester.tap(
        find.byKey(const ValueKey('employee-account-status-confirm')),
      );
      await tester.pumpAndSettle();
      expect(statusGuide.completed, isTrue);
      account = await (db.select(
        db.localStaffAccounts,
      )..where((row) => row.username.equals('reception.one'))).getSingle();
      expect(account.enabled, isFalse);

      final auditGuide = AssistantWorkflowRuntime.session;
      auditGuide.start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == 'employee.audit.review',
        ),
      );
      await tester.tap(find.byKey(const ValueKey('users-tab-audit')));
      await tester.pumpAndSettle();
      expect(auditGuide.step?.targetId, 'employee.audit.entries');
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is GuideTarget && widget.id == 'employee.audit.entries',
        ),
        findsOneWidget,
      );
      expect(auditGuide.advanceEducationalStep(), isTrue);
      expect(auditGuide.completed, isTrue);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            localAuthServiceProvider.overrideWith((ref) => auth),
            usersAccessRepositoryProvider.overrideWith(
              (ref) => UsersAccessRepository(db),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: buildTopGymTheme(Brightness.light),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: UsersAccessScreen(
                  actor: owner,
                  isActive: true,
                  assistantRecordSelection: AssistantRecordSelection(
                    id: account.id,
                    entityType: 'employee',
                    requestId: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Reception Lead'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
