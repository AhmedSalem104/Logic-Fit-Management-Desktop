import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/users_access/data/users_access_repository.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late LocalAuthService auth;
  late LocalStaffSession owner;
  late LocalStaffSession staff;
  late UsersAccessRepository users;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    auth = LocalAuthService(db, iterations: 1000);
    owner = await auth.createFirstOwner(
      username: 'owner.access',
      displayName: 'Access Owner',
      password: 'owner-password-123',
    );
    staff = await auth.provisionStaff(
      actor: owner,
      username: 'staff.access',
      displayName: 'Access Staff',
      password: 'staff-password-123',
      role: StaffRole.staff,
    );
    users = UsersAccessRepository(db);
  });

  tearDown(() => db.close());

  test('landing page skips hidden screens in sidebar order', () {
    expect(
      WorkspaceLandingResolver.resolve({AppPermissionCatalog.membersView}),
      AppRouteId.members,
    );
    expect(
      WorkspaceLandingResolver.resolve({
        AppPermissionCatalog.attendanceView,
        AppPermissionCatalog.membersView,
      }),
      AppRouteId.members,
    );
    expect(
      WorkspaceLandingResolver.resolve({
        AppPermissionCatalog.attendanceView,
        AppPermissionCatalog.packagesView,
      }),
      AppRouteId.attendance,
    );
  });

  test(
    'allowed startup preference is honored; hidden preference falls forward',
    () {
      final permissions = {
        AppPermissionCatalog.attendanceView,
        AppPermissionCatalog.membersView,
      };
      expect(
        WorkspaceLandingResolver.resolve(
          permissions,
          preferredPageId: 'attendance',
        ),
        AppRouteId.attendance,
      );
      expect(
        WorkspaceLandingResolver.resolve(
          permissions,
          preferredPageId: 'dashboard',
        ),
        AppRouteId.members,
      );
      expect(WorkspaceLandingResolver.resolve(const {}), isNull);
    },
  );

  test('every application route has a permission checkbox definition', () {
    final routeCodes = AppRouteRegistry.routes
        .map((route) => route.permissionCode)
        .toSet();
    final screenCodes = AppPermissionCatalog.screens
        .map((screen) => screen.viewCode)
        .toSet();
    expect(screenCodes, routeCodes);
    expect(
      AppPermissionCatalog.screens,
      hasLength(AppRouteRegistry.routes.length),
    );
    expect(AppPermissionCatalog.allCodes, containsAll(routeCodes));
    expect(AppPermissionCatalog.defaultsForRole('staff'), isNotEmpty);
    expect(AppPermissionCatalog.defaultsForRole('unknown'), isEmpty);
  });

  test(
    'per-user screen and action overrides persist, audit, and apply at login',
    () async {
      final service = PermissionAuthorizationService(db);
      final defaults = await service.effectivePermissions(staff.id);
      final selected = {...defaults}
        ..remove(AppPermissionCatalog.membersView)
        ..remove(AppPermissionCatalog.membersCreate)
        ..add(AppPermissionCatalog.pricesView)
        ..add(AppPermissionCatalog.pricesEdit);

      await users.savePermissions(
        actorId: owner.id,
        targetUserId: staff.id,
        allowedCodes: selected,
      );

      expect(
        await service.hasPermission(staff.id, AppPermissionCatalog.membersView),
        isFalse,
      );
      expect(
        await service.hasPermission(
          staff.id,
          AppPermissionCatalog.membersCreate,
        ),
        isFalse,
      );
      expect(
        await service.hasPermission(staff.id, AppPermissionCatalog.pricesView),
        isTrue,
      );
      expect(
        await service.hasPermission(staff.id, AppPermissionCatalog.pricesEdit),
        isTrue,
      );
      expect(await service.hasPermission(staff.id, 'unknown.action'), isFalse);

      final signedIn = await auth.authenticate(
        username: staff.username,
        password: 'staff-password-123',
      );
      expect(signedIn.hasPermission(AppPermissionCatalog.membersView), isFalse);
      expect(signedIn.hasPermission(AppPermissionCatalog.pricesEdit), isTrue);

      final audit =
          await (db.select(db.auditLogs)
                ..where((row) => row.action.equals('user.permissions.update')))
              .getSingle();
      expect(audit.actorId, owner.id);
      expect(audit.entityId, staff.id);
      expect(audit.priorStateJson, contains(AppPermissionCatalog.membersView));
      expect(audit.nextStateJson, contains(AppPermissionCatalog.pricesEdit));

      await users.resetPermissionsToRoleDefaults(
        actorId: owner.id,
        targetUserId: staff.id,
      );
      expect(
        await service.hasPermission(staff.id, AppPermissionCatalog.membersView),
        isTrue,
      );
      expect(
        await service.hasPermission(staff.id, AppPermissionCatalog.pricesEdit),
        isFalse,
      );
      expect(
        await (db.select(
          db.userPermissionOverrides,
        )..where((row) => row.userId.equals(staff.id))).get(),
        isEmpty,
      );
    },
  );

  test(
    'unauthorized repository mutation is denied before any member write',
    () async {
      final service = PermissionAuthorizationService(db);
      final defaults = await service.effectivePermissions(staff.id);
      defaults.remove(AppPermissionCatalog.membersCreate);
      await users.savePermissions(
        actorId: owner.id,
        targetUserId: staff.id,
        allowedCodes: defaults,
      );

      final repository = GymRepository(db, actorId: staff.id);
      await expectLater(
        repository.createMember(
          actor: staff.id,
          memberCode: 'MEM-TEST-SECURE',
          name: 'Test Member',
          phone: '01012345678',
        ),
        throwsStateError,
      );
      expect(await db.select(db.members).get(), isEmpty);
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    },
  );

  test(
    'screen visibility is enforced by member and attendance read services',
    () async {
      final selected = await PermissionAuthorizationService(
        db,
      ).effectivePermissions(staff.id);
      selected
        ..remove(AppPermissionCatalog.membersView)
        ..remove(AppPermissionCatalog.attendanceView)
        ..remove(AppPermissionCatalog.attendanceCheckIn);
      await users.savePermissions(
        actorId: owner.id,
        targetUserId: staff.id,
        allowedCodes: selected,
      );
      final repository = GymRepository(db, actorId: staff.id);
      await expectLater(
        repository.listMemberSummaries(businessDate: DateTime(2026, 11, 26)),
        throwsStateError,
      );
      await expectLater(
        repository.findAttendanceMembers('MEM-001'),
        throwsStateError,
      );
      await expectLater(
        repository.checkIn(
          memberId: 'not-reached',
          instant: DateTime.utc(2026, 11, 26, 9),
          businessDate: DateTime(2026, 11, 26),
          actor: staff.id,
          authorizedOverride: false,
        ),
        throwsStateError,
      );
      expect(await db.select(db.attendanceVisits).get(), isEmpty);
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    },
  );

  test(
    'permission update and its audit roll back atomically on audit failure',
    () async {
      final service = PermissionAuthorizationService(db);
      final before = await service.effectivePermissions(staff.id);
      await db.customStatement('''
      CREATE TRIGGER reject_permission_audit
      BEFORE INSERT ON audit_logs
      WHEN NEW.action = 'user.permissions.update'
      BEGIN SELECT RAISE(ABORT, 'audit failure'); END
    ''');
      final changed = {...before}..remove(AppPermissionCatalog.membersCreate);

      await expectLater(
        users.savePermissions(
          actorId: owner.id,
          targetUserId: staff.id,
          allowedCodes: changed,
        ),
        throwsA(anything),
      );
      expect(await service.effectivePermissions(staff.id), before);
      expect(
        await (db.select(
          db.auditLogs,
        )..where((row) => row.action.equals('user.permissions.update'))).get(),
        isEmpty,
      );
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    },
  );

  test(
    'non-owner cannot grant protected operations or edit another owner',
    () async {
      final defaults = await PermissionAuthorizationService(
        db,
      ).effectivePermissions(staff.id);
      await expectLater(
        users.savePermissions(
          actorId: owner.id,
          targetUserId: staff.id,
          allowedCodes: {...defaults, AppPermissionCatalog.usersView},
        ),
        throwsArgumentError,
      );
      await expectLater(
        users.savePermissions(
          actorId: owner.id,
          targetUserId: owner.id,
          allowedCodes: AppPermissionCatalog.defaultsForRole('staff'),
        ),
        throwsStateError,
      );
    },
  );
}
