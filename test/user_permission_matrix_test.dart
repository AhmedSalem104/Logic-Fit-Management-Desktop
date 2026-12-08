import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/users_access/data/users_access_repository.dart';
import 'package:top_gym_app/features/users_access/presentation/user_permission_matrix.dart';
import 'package:top_gym_app/l10n/generated/app_localizations.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  testWidgets(
    'permission guide completes only after the authorized repository save',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final auth = LocalAuthService(db, iterations: 1000);
      final owner = await auth.createFirstOwner(
        username: 'owner.permission-guide',
        displayName: 'Permission Guide Owner',
        password: 'owner-password-123',
      );
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'staff.permission-guide',
        displayName: 'Permission Guide Staff',
        password: 'staff-password-123',
        role: StaffRole.staff,
      );
      final repository = UsersAccessRepository(db);
      final before = await repository.loadPermissions(
        actorId: owner.id,
        targetUserId: staff.id,
      );
      final action = AppPermissionCatalog.membersEdit;
      final expected = !before.current.contains(action);
      final guide = AssistantWorkflowRuntime.session;
      addTearDown(guide.cancel);
      guide.start(
        GuidedWorkflowRegistry.workflows.singleWhere(
          (item) => item.id == 'employee.permissions.update',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: buildTopGymTheme(Brightness.light),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: UserPermissionMatrix(
                actorId: owner.id,
                accounts: repository.listAccounts(actorId: owner.id),
                repository: repository,
                onSaved: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        GuideTargetRegistry.instance.find(
          'employee.permissions.employee',
          AppRouteId.usersAccess,
        ),
        isNotNull,
      );
      expect(
        GuideTargetRegistry.instance.find(
          'employee.permissions.matrix',
          AppRouteId.usersAccess,
        ),
        isNotNull,
      );
      expect(
        GuideTargetRegistry.instance.find(
          'employee.permissions.save',
          AppRouteId.usersAccess,
        ),
        isNotNull,
      );

      expect(guide.completeEvent('employee.permissions.update.open'), isTrue);
      expect(guide.step?.targetId, 'employee.permissions.employee');
      expect(guide.advanceEducationalStep(), isTrue);
      expect(guide.step?.targetId, 'employee.permissions.matrix');
      expect(guide.advanceEducationalStep(), isTrue);
      expect(guide.step?.targetId, 'employee.permissions.save');
      expect(guide.completed, isFalse);

      final screen = AppPermissionCatalog.screenFor('members')!;
      await tester.tap(find.byKey(ValueKey('permission-screen-members')));
      await tester.pumpAndSettle();
      final checkbox = find.byKey(ValueKey('permission-${staff.id}-$action'));
      await tester.tap(checkbox);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('permissionSave')));
      await tester.pumpAndSettle();

      final after = await repository.loadPermissions(
        actorId: owner.id,
        targetUserId: staff.id,
      );
      expect(after.current.contains(action), expected);
      expect(after.current, contains(screen.viewCode));
      expect(guide.completed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'screen and action checkboxes save separately for selected staff',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final auth = LocalAuthService(db, iterations: 1000);
      final owner = await auth.createFirstOwner(
        username: 'owner.matrix',
        displayName: 'Matrix Owner',
        password: 'owner-password-123',
      );
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'staff.matrix',
        displayName: 'Matrix Staff',
        password: 'staff-password-123',
        role: StaffRole.staff,
      );
      final repository = UsersAccessRepository(db);
      var saved = false;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: buildTopGymTheme(Brightness.light),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: UserPermissionMatrix(
                actorId: owner.id,
                accounts: repository.listAccounts(actorId: owner.id),
                repository: repository,
                onSaved: () => saved = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final screen = AppPermissionCatalog.screenFor('members')!;
      final screenCheckbox = find.byKey(
        ValueKey('permission-${staff.id}-${screen.viewCode}'),
      );
      final actionCheckbox = find.byKey(
        ValueKey('permission-${staff.id}-${AppPermissionCatalog.membersEdit}'),
      );
      expect(screenCheckbox, findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('permission-screen-members')));
      await tester.pumpAndSettle();
      expect(actionCheckbox, findsOneWidget);
      await tester.tap(actionCheckbox);
      await tester.pumpAndSettle();
      await tester.tap(screenCheckbox);
      await tester.pumpAndSettle();
      final actionTile = tester.widget<CheckboxListTile>(actionCheckbox);
      expect(actionTile.onChanged, isNull);
      await tester.tap(find.byKey(const ValueKey('permissionSave')));
      await tester.pumpAndSettle();

      final effective = PermissionAuthorizationService(db);
      expect(await effective.hasPermission(staff.id, screen.viewCode), isFalse);
      expect(
        await effective.hasPermission(
          staff.id,
          AppPermissionCatalog.membersEdit,
        ),
        isTrue,
      );
      expect(saved, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
