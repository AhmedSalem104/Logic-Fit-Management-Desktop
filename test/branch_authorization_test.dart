import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/branches/data/branch_repository.dart';
import 'package:top_gym_app/features/branches/domain/branch_authorization_service.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late LocalAuthService auth;
  late LocalStaffSession owner;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    auth = LocalAuthService(db, iterations: 10);
    owner = await auth.createFirstOwner(
      username: 'owner.branch',
      displayName: 'Owner',
      password: 'branch-test-passphrase',
    );
  });

  tearDown(() => db.close());

  test(
    'bootstrap creates MAIN and optional sections without classifying members',
    () async {
      final branch = await (db.select(
        db.branches,
      )..where((row) => row.code.equals('MAIN'))).getSingle();
      expect(branch.id, BranchBootstrap.mainId);
      expect(branch.name, 'TOP GYM — الفرع الرئيسي');

      final sections = await (db.select(
        db.branchSections,
      )..where((row) => row.branchId.equals(branch.id))).get();
      expect(sections.map((row) => row.code).toSet(), {
        'men',
        'women',
        'mixed',
      });
      expect(sections.every((row) => row.isEnabled), isTrue);

      await db
          .into(db.members)
          .insert(
            MembersCompanion.insert(
              id: 'branch-default-member',
              memberCode: 'BR-001',
              name: 'Test member',
              phone: '01000000000',
              createdAt: DateTime.utc(2026, 11, 24),
            ),
          );
      final member = await db.select(db.members).getSingle();
      expect(member.branchId, BranchBootstrap.mainId);
      expect(member.sectionId, isNull);

      // Startup bootstrap is idempotent and does not duplicate sections/grants.
      await db.ensureMainBranch();
      expect(await db.select(db.branchSections).get(), hasLength(3));
      expect(await db.select(db.userBranchAssignments).get(), hasLength(1));
    },
  );

  test(
    'owner has all-branch access; manager needs an explicit branch grant',
    () async {
      final manager = await auth.provisionStaff(
        actor: owner,
        username: 'manager.branch',
        displayName: 'Manager',
        password: 'manager-branch-passphrase',
        role: StaffRole.manager,
      );
      final now = DateTime.now().toUtc();
      const secondBranchId = '7f341854-36a8-5fca-88e4-33be0d25c702';
      await db
          .into(db.branches)
          .insert(
            BranchesCompanion.insert(
              id: secondBranchId,
              code: 'NORTH',
              name: 'North Branch',
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.members)
          .insert(
            MembersCompanion.insert(
              id: 'north-branch-member',
              branchId: const Value(secondBranchId),
              memberCode: 'NORTH-001',
              name: 'Branch member',
              phone: '01012345678',
              createdAt: now,
            ),
          );
      await expectLater(
        GymRepository(db).createMember(
          actor: owner.id,
          memberCode: 'MAIN-001',
          name: 'Duplicate phone',
          phone: '01012345678',
        ),
        throwsA(isA<DuplicateMemberPhoneException>()),
        reason: 'Phone uniqueness remains global across branch boundaries.',
      );

      final authorization = BranchAuthorizationService(db);
      await authorization.requireAccess(
        userId: owner.id,
        branchId: secondBranchId,
        write: true,
      );
      await authorization.requireAccess(
        userId: manager.id,
        branchId: BranchBootstrap.mainId,
      );
      await expectLater(
        authorization.requireAccess(
          userId: manager.id,
          branchId: secondBranchId,
        ),
        throwsStateError,
      );

      await BranchRepository(db).assignUser(
        actorId: owner.id,
        userId: manager.id,
        branchId: secondBranchId,
      );
      await authorization.requireAccess(
        userId: manager.id,
        branchId: secondBranchId,
        write: true,
      );
      expect(
        await (db.select(
          db.auditLogs,
        )..where((row) => row.action.equals('branch.access.granted'))).get(),
        hasLength(2),
        reason: 'Provisioning and delegated branch access are audited.',
      );
    },
  );

  test('inactive account and branch cannot be used for writes', () async {
    final staff = await auth.provisionStaff(
      actor: owner,
      username: 'staff.branch',
      displayName: 'Staff',
      password: 'staff-branch-passphrase',
      role: StaffRole.staff,
    );
    final authorization = BranchAuthorizationService(db);
    await (db.update(db.branches)
          ..where((row) => row.id.equals(BranchBootstrap.mainId)))
        .write(const BranchesCompanion(isActive: Value(false)));
    await expectLater(
      authorization.requireAccess(
        userId: staff.id,
        branchId: BranchBootstrap.mainId,
        write: true,
      ),
      throwsStateError,
    );
    await (db.update(db.localStaffAccounts)
          ..where((row) => row.id.equals(staff.id)))
        .write(const LocalStaffAccountsCompanion(enabled: Value(false)));
    await expectLater(
      authorization.requireAccess(
        userId: staff.id,
        branchId: BranchBootstrap.mainId,
      ),
      throwsStateError,
    );
  });
}
