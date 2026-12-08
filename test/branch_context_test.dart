import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/branches/data/branch_repository.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late LocalAuthService auth;
  late LocalStaffSession owner;
  late BranchRepository branches;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    auth = LocalAuthService(db, iterations: 10);
    owner = await auth.createFirstOwner(
      username: 'owner.context',
      displayName: 'Owner',
      password: 'branch-context-test-pass',
    );
    branches = BranchRepository(db);
  });

  tearDown(() => db.close());

  test(
    'branch selection persists and member reads remain branch-scoped',
    () async {
      final outboxBefore = await db.select(db.syncOutbox).get();
      final northId = await branches.createBranch(
        actorId: owner.id,
        code: 'NORTH',
        name: 'North Club',
      );
      final northSections = await branches.listSections(northId);
      expect(northSections, hasLength(3));
      final women = northSections.singleWhere(
        (section) => section.code == 'women',
      );

      await branches.selectBranch(userId: owner.id, branchId: northId);
      expect(await branches.preferredBranchId(owner.id), northId);

      final north = GymRepository(db, branchId: northId, actorId: owner.id);
      final memberId = await north.createMember(
        actor: owner.id,
        memberCode: 'NORTH-001',
        name: 'North member',
        phone: '01012345678',
        sectionId: women.id,
      );
      final stored = await (db.select(
        db.members,
      )..where((row) => row.id.equals(memberId))).getSingle();
      expect(stored.branchId, northId);
      expect(stored.sectionId, women.id);

      final northMembers = await north.listMemberSummaries(
        businessDate: DateTime(2026, 11, 24),
      );
      final mainMembers = await GymRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      ).listMemberSummaries(businessDate: DateTime(2026, 11, 24));
      expect(northMembers.map((row) => row.member.id), [memberId]);
      expect(mainMembers, isEmpty);
      expect(await north.findAttendanceMembers('NORTH-001'), hasLength(1));
      expect(
        await GymRepository(
          db,
          branchId: BranchBootstrap.mainId,
          actorId: owner.id,
        ).findAttendanceMembers('NORTH-001'),
        isEmpty,
      );

      await expectLater(
        north.createMember(
          actor: owner.id,
          memberCode: 'NORTH-002',
          name: 'Duplicate phone',
          phone: '01012345678',
        ),
        throwsA(isA<DuplicateMemberPhoneException>()),
      );
      expect(
        await db.select(db.syncOutbox).get(),
        hasLength(outboxBefore.length + 1),
      );
    },
  );

  test('branch CRUD, section assignment and permissions are audited', () async {
    final manager = await auth.provisionStaff(
      actor: owner,
      username: 'manager.context',
      displayName: 'Manager',
      password: 'branch-manager-test-pass',
      role: StaffRole.manager,
    );
    final branchId = await branches.createBranch(
      actorId: owner.id,
      code: 'WEST',
      name: 'West Club',
    );
    await branches.assignUser(
      actorId: owner.id,
      userId: manager.id,
      branchId: branchId,
    );
    final section = (await branches.listSections(branchId)).first;
    final repository = GymRepository(
      db,
      branchId: branchId,
      actorId: manager.id,
    );
    final memberId = await repository.createMember(
      actor: manager.id,
      memberCode: 'WEST-001',
      name: 'West member',
      phone: '01098765432',
    );
    await branches.assignMemberSection(
      actorId: manager.id,
      branchId: branchId,
      memberId: memberId,
      sectionId: section.id,
    );
    final classified = await (db.select(
      db.members,
    )..where((row) => row.id.equals(memberId))).getSingle();
    expect(classified.sectionId, section.id);

    await expectLater(
      branches.setSectionEnabled(
        actorId: manager.id,
        branchId: branchId,
        sectionId: section.id,
        enabled: false,
      ),
      throwsStateError,
    );
    await branches.updateBranch(
      actorId: owner.id,
      branchId: branchId,
      name: 'West Updated',
    );
    await branches.setBranchActive(
      actorId: owner.id,
      branchId: branchId,
      active: false,
    );
    await expectLater(
      repository.createMember(
        actor: manager.id,
        memberCode: 'WEST-002',
        name: 'Inactive branch member',
        phone: '01098765431',
      ),
      throwsStateError,
    );
    await branches.setBranchActive(
      actorId: owner.id,
      branchId: branchId,
      active: true,
    );
    await branches.archiveBranch(actorId: owner.id, branchId: branchId);
    await expectLater(
      branches.selectBranch(userId: owner.id, branchId: branchId),
      throwsStateError,
    );
    await branches.restoreBranch(actorId: owner.id, branchId: branchId);

    final audit = await (db.select(
      db.auditLogs,
    )..where((row) => row.branchId.equals(branchId))).get();
    expect(
      audit.map((row) => row.action),
      containsAll([
        'branch.create',
        'branch.access.granted',
        'member.section.update',
        'branch.update',
        'branch.deactivate',
        'branch.activate',
        'branch.archive',
        'branch.restore',
      ]),
    );
  });

  test(
    'dashboard aggregate counts include only active branch context',
    () async {
      final branchId = await branches.createBranch(
        actorId: owner.id,
        code: 'EAST',
        name: 'East Club',
      );
      final north = GymRepository(db, branchId: branchId, actorId: owner.id);
      await north.createMember(
        actor: owner.id,
        memberCode: 'EAST-001',
        name: 'East member',
        phone: '01011112222',
      );
      final date = DateTime(2026, 11, 24);
      final summary = await north.getDashboardSummary(
        businessDate: date,
        nowUtc: DateTime.utc(2026, 11, 24, 12),
        dayStartUtc: DateTime.utc(2026, 11, 23, 22),
        nextDayStartUtc: DateTime.utc(2026, 11, 24, 22),
      );
      expect(summary.totalMembers, 1);
      expect(summary.visitsToday, 0);
      final days = [
        (
          day: date,
          startUtc: DateTime.utc(2026, 11, 23, 22),
          nextDayStartUtc: DateTime.utc(2026, 11, 24, 22),
        ),
      ];
      final analytics = await north.getDashboardAnalytics(
        calendarDays: days,
        asOfDate: date,
      );
      expect(analytics.uniqueVisits, 0);
    },
  );
}
