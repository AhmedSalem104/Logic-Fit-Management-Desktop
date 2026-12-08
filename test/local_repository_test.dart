import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late GymRepository repository;
  late String actor;
  late LocalStaffSession owner;
  final now = DateTime.utc(2025, 1, 5, 9);

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
      username: 'owner.test',
      displayName: 'Test Owner',
      password: 'long-test-passphrase',
    );
    actor = owner.id;
    repository = GymRepository(db);
  });

  tearDown(() async => db.close());

  Future<String> member() => repository.createMember(
    actor: actor,
    memberCode: 'TG-1001',
    name: 'مشترك تجريبي',
    phone: '01000000000',
    createdAt: now,
  );

  test(
    'attendance lookup resolves opaque QR and localized phone digits',
    () async {
      final memberId = await member();
      final row = await (db.select(
        db.members,
      )..where((m) => m.id.equals(memberId))).getSingle();
      expect(row.qrToken, isNotNull);
      expect(
        await repository.findAttendanceMembers('TOPGYM:01000000000'),
        isEmpty,
        reason:
            'An unknown QR must never fall back to a matching phone number.',
      );
      expect(
        await repository.findAttendanceMembers('TOPGYM:$memberId'),
        hasLength(1),
      );
      expect(
        await repository.findAttendanceMembers('TOPGYM:${row.qrToken}'),
        hasLength(1),
      );
      expect(
        await repository.findAttendanceMembers('TOPGYM:${row.qrToken}\r\n'),
        hasLength(1),
        reason: 'USB barcode scanners commonly append Enter/CRLF.',
      );
      expect(
        await repository.findAttendanceMembers('LOGICFIT:${row.qrToken}'),
        hasLength(1),
        reason: 'The stable opaque token accepts the current brand prefix too.',
      );
      expect(
        await repository.findAttendanceMembers(row.qrToken!),
        hasLength(1),
      );
      expect(await repository.findAttendanceMembers(memberId), hasLength(1));
      expect(await repository.findAttendanceMembers('tg-1001'), hasLength(1));
      expect(await repository.findAttendanceMembers('1001'), hasLength(1));
      expect(
        await repository.findAttendanceMembers('010-0000-0000'),
        hasLength(1),
        reason: 'Formatted phone input is normalized before comparison.',
      );
      final localizedPhone = String.fromCharCodes(
        '01000000000'.codeUnits.map(
          (digit) => digit == 48
              ? 0x0660
              : digit == 49
              ? 0x0661
              : digit,
        ),
      );
      expect(
        await repository.findAttendanceMembers(localizedPhone),
        hasLength(1),
      );
      final extendedArabicPhone = String.fromCharCodes(
        '01000000000'.codeUnits.map(
          (digit) => digit == 48
              ? 0x06f0
              : digit == 49
              ? 0x06f1
              : digit,
        ),
      );
      expect(
        await repository.findAttendanceMembers(extendedArabicPhone),
        hasLength(1),
      );
    },
  );

  test(
    'schema version 7 creates the local schema and passes SQLite foreign-key check',
    () async {
      expect(db.schemaVersion, 18);
      final tableRows = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      final tableNames = tableRows
          .map((row) => row.read<String>('name'))
          .toSet();
      expect(
        tableNames,
        containsAll({
          'members',
          'local_staff_accounts',
          'subscriptions',
          'payments',
          'audit_logs',
          'sync_outbox',
          'branches',
          'branch_sections',
          'user_branch_assignments',
        }),
      );
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    },
  );

  test(
    'repository rejects unprovisioned actors and blocks staff money writes',
    () async {
      await expectLater(
        repository.createMember(
          actor: 'local-staff',
          memberCode: 'TG-NOAUTH',
          name: 'Unauthorized',
          phone: '',
        ),
        throwsStateError,
      );

      final staff = await LocalAuthService(db, iterations: 10).provisionStaff(
        actor: owner,
        username: 'staff.test',
        displayName: 'Test Staff',
        password: 'long-test-passphrase',
        role: StaffRole.staff,
      );
      await expectLater(
        repository.registerMember(
          actor: staff.id,
          name: 'Unauthorized subscription sale',
          phone: '01000000001',
          registrationDate: now,
          planCode: 'gym_only',
          membershipTypeCode: 'monthly',
          startDate: now,
          now: now,
        ),
        throwsStateError,
      );
      expect(await db.select(db.members).get(), isEmpty);
      final memberId = await repository.createMember(
        actor: staff.id,
        memberCode: 'TG-STAFF',
        name: 'Staff Member',
        phone: '01000000002',
      );
      await expectLater(
        repository.createSubscription(
          memberId: memberId,
          planCode: 'gym_only',
          membershipTypeCode: 'monthly',
          actor: staff.id,
          startDate: now,
          now: now,
        ),
        throwsStateError,
      );
      final subscriptionId = await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: owner.id,
        startDate: now,
        now: now,
      );
      await expectLater(
        repository.renew(
          memberId: memberId,
          planCode: 'gym_only',
          membershipTypeCode: 'monthly',
          actor: staff.id,
          renewalDate: now,
          now: now,
        ),
        throwsStateError,
      );
      await expectLater(
        repository.recordPayment(
          subscriptionId: subscriptionId,
          actor: staff.id,
          amountMinor: 1000,
          method: PaymentMethod.cash,
          paidAt: now,
        ),
        throwsStateError,
      );
      expect(await db.select(db.payments).get(), isEmpty);
    },
  );

  test(
    'seeds only the two approved one-month plans and preserves plan price',
    () async {
      await db.seedApprovedPlans();
      final plans = await db.select(db.membershipPlans).get();
      expect(plans.map((p) => p.code).toSet(), {'gym_only', 'gym_cardio'});
      expect(
        plans.singleWhere((p) => p.code == 'gym_only').defaultPriceMinor,
        35000,
      );
    },
  );

  test(
    'zero advance creates no payment; payment, refund, adjustment and outbox are atomic',
    () async {
      final memberId = await member();
      final subscriptionId = await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
      );
      expect(await db.select(db.payments).get(), isEmpty);
      expect(await repository.outstandingMinor(subscriptionId), 35000);

      final paymentId = await repository.recordPayment(
        subscriptionId: subscriptionId,
        actor: actor,
        amountMinor: 35000,
        method: PaymentMethod.cash,
        paidAt: now,
      );
      expect(await repository.outstandingMinor(subscriptionId), 0);

      await repository.refund(
        paymentId: paymentId,
        actor: actor,
        amountMinor: 5000,
        method: PaymentMethod.cash,
        reason: 'تصحيح مبلغ',
        refundedAt: now,
        authorized: true,
      );
      expect(await repository.outstandingMinor(subscriptionId), 5000);
      await repository.adjustBalance(
        subscriptionId: subscriptionId,
        actor: actor,
        amountMinor: 5000,
        waiver: true,
        reason: 'تسوية معتمدة',
        authorized: true,
        at: now,
      );
      expect(await repository.outstandingMinor(subscriptionId), 0);
      expect(
        (await db.select(db.auditLogs).get())
            .where((row) => row.action != 'auth.bootstrap')
            .length,
        5,
      );
      final outbox = await (db.select(
        db.syncOutbox,
      )..orderBy([(row) => OrderingTerm.asc(row.sequence)])).get();
      expect(outbox.map((row) => row.sequence), [1, 2, 3, 4, 5]);
      expect(outbox.map((row) => row.payloadHash).toSet().length, 5);
    },
  );

  test(
    'rejects over-refund and leaves no partial refund or outbox event',
    () async {
      final memberId = await member();
      final subscriptionId = await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
        advancePaymentMinor: 35000,
        paymentMethod: PaymentMethod.transfer,
      );
      final payment = (await db.select(db.payments).getSingle());
      await expectLater(
        repository.refund(
          paymentId: payment.id,
          actor: actor,
          amountMinor: 35001,
          method: PaymentMethod.transfer,
          reason: 'زائد',
          refundedAt: now,
          authorized: true,
        ),
        throwsStateError,
      );
      expect(await db.select(db.refunds).get(), isEmpty);
      expect(await repository.outstandingMinor(subscriptionId), 0);
      final outbox = await (db.select(
        db.syncOutbox,
      )..orderBy([(row) => OrderingTerm.asc(row.sequence)])).get();
      expect(outbox.length, 3);
      expect(outbox.map((row) => row.operationType), [
        'member.create',
        'subscription.create',
        'payment.record',
      ]);
    },
  );

  test(
    'wrong receipt is voided and replaced atomically without changing its amount',
    () async {
      final memberId = await member();
      final subscriptionId = await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
        advancePaymentMinor: 20000,
        paymentMethod: PaymentMethod.cash,
      );
      final original = await db.select(db.payments).getSingle();
      final replacementId = await repository.replacePayment(
        paymentId: original.id,
        actor: actor,
        replacementAmountMinor: 15000,
        replacementMethod: PaymentMethod.transfer,
        reason: 'المبلغ غير صحيح',
        paidAt: now,
        authorized: true,
      );
      final rows = await db.select(db.payments).get();
      final voided = rows.singleWhere((payment) => payment.id == original.id);
      expect(voided.amountMinor, 20000);
      expect(voided.voidedAt, isA<DateTime>());
      expect(
        rows.singleWhere((payment) => payment.id == replacementId).amountMinor,
        15000,
      );
      expect(await repository.outstandingMinor(subscriptionId), 20000);
    },
  );

  test('installment cannot exceed current net balance', () async {
    final memberId = await member();
    final subscriptionId = await repository.createSubscription(
      memberId: memberId,
      planCode: 'gym_only',
      membershipTypeCode: 'monthly',
      actor: actor,
      startDate: DateTime(2025, 1, 1),
      now: now,
    );
    final outboxBefore = (await db.select(db.syncOutbox).get()).length;
    await expectLater(
      repository.recordPayment(
        subscriptionId: subscriptionId,
        actor: actor,
        amountMinor: 35001,
        method: PaymentMethod.cash,
        paidAt: now,
      ),
      throwsStateError,
    );
    expect(await db.select(db.payments).get(), isEmpty);
    expect((await db.select(db.syncOutbox).get()).length, outboxBefore);
  });

  test(
    'freeze count is lifetime three and cancellation returns one opportunity',
    () async {
      final memberId = await member();
      final subscriptionId = await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
      );
      final first = await repository.createFreeze(
        memberId: memberId,
        subscriptionId: subscriptionId,
        startDate: DateTime(2025, 1, 1),
        endDate: DateTime(2025, 1, 1),
        today: DateTime(2025, 1, 5),
        actor: actor,
      );
      await repository.createFreeze(
        memberId: memberId,
        subscriptionId: subscriptionId,
        startDate: DateTime(2025, 1, 2),
        endDate: DateTime(2025, 1, 2),
        today: DateTime(2025, 1, 5),
        actor: actor,
      );
      await repository.cancelFreeze(
        freezeId: first,
        actor: actor,
        reason: 'إدخال بالخطأ',
        at: now,
        authorized: true,
      );
      await repository.createFreeze(
        memberId: memberId,
        subscriptionId: subscriptionId,
        startDate: DateTime(2025, 1, 3),
        endDate: DateTime(2025, 1, 3),
        today: DateTime(2025, 1, 5),
        actor: actor,
      );
      await repository.createFreeze(
        memberId: memberId,
        subscriptionId: subscriptionId,
        startDate: DateTime(2025, 1, 4),
        endDate: DateTime(2025, 1, 4),
        today: DateTime(2025, 1, 5),
        actor: actor,
      );
      await expectLater(
        repository.createFreeze(
          memberId: memberId,
          subscriptionId: subscriptionId,
          startDate: DateTime(2025, 1, 5),
          endDate: DateTime(2025, 1, 5),
          today: DateTime(2025, 1, 5),
          actor: actor,
        ),
        throwsStateError,
      );
    },
  );

  test(
    'resuming an active freeze restores access but consumes its quota',
    () async {
      final memberId = await member();
      final subscriptionId = await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
      );
      final freezeId = await repository.createFreeze(
        memberId: memberId,
        subscriptionId: subscriptionId,
        startDate: DateTime(2025, 1, 5),
        endDate: DateTime(2025, 1, 8),
        today: now,
        actor: actor,
      );

      await repository.resumeFreeze(freezeId: freezeId, actor: actor, at: now);
      final freeze = await (db.select(
        db.membershipFreezes,
      )..where((f) => f.id.equals(freezeId))).getSingle();
      expect(freeze.status, 'resumed');
      final summary = (await repository.listMemberSummaries(
        businessDate: DateTime(2025, 1, 5),
      )).single;
      expect(summary.status, 'active');
      expect(summary.freezesUsed, 1);
      expect(
        (await db.select(db.syncOutbox).get()).any(
          (event) => event.operationType == 'membership_freeze.resume',
        ),
        isTrue,
      );

      await repository.checkIn(
        memberId: memberId,
        instant: now,
        businessDate: DateTime(2025, 1, 5),
        actor: actor,
        authorizedOverride: false,
      );
    },
  );

  test(
    'attendance is unique per date and auto checkout uses the scheduled 60-minute time',
    () async {
      final memberId = await member();
      await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
      );
      final checkIn = DateTime.utc(2025, 1, 5, 10);
      final visitId = await repository.checkIn(
        memberId: memberId,
        instant: checkIn,
        businessDate: DateTime(2025, 1, 5),
        actor: actor,
        authorizedOverride: false,
      );
      await expectLater(
        repository.checkIn(
          memberId: memberId,
          instant: checkIn.add(const Duration(hours: 2)),
          businessDate: DateTime(2025, 1, 5),
          actor: actor,
          authorizedOverride: false,
        ),
        throwsA(anything),
      );
      expect(
        await repository.closeDueVisits(
          now: checkIn.add(const Duration(minutes: 59)),
          systemActor: 'scheduler',
        ),
        0,
      );
      expect(
        await repository.closeDueVisits(
          now: checkIn.add(const Duration(minutes: 60)),
          systemActor: 'scheduler',
        ),
        1,
      );
      final visit = await (db.select(
        db.attendanceVisits,
      )..where((v) => v.id.equals(visitId))).getSingle();
      expect(
        visit.checkOutAt!.isAtSameMomentAs(
          checkIn.add(const Duration(minutes: 60)),
        ),
        isTrue,
      );
      expect(visit.checkoutType, 'auto_estimated');
      expect(
        await repository.closeDueVisits(
          now: checkIn.add(const Duration(hours: 2)),
          systemActor: 'scheduler',
        ),
        0,
      );
    },
  );

  test(
    'daily visit lookup supports scan checkout and rejects a second visit',
    () async {
      final memberId = await member();
      await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
      );
      final checkIn = DateTime.utc(2025, 1, 5, 10);
      final visitId = await repository.checkIn(
        memberId: memberId,
        instant: checkIn,
        businessDate: DateTime(2025, 1, 5),
        actor: actor,
        authorizedOverride: false,
      );
      final open = await repository.findAttendanceVisitForDay(
        memberId: memberId,
        businessDate: DateTime(2025, 1, 5),
      );
      expect(open?.id, visitId);
      expect(open?.checkOutAt, isNull);

      expect(
        await repository.manualCheckout(
          visitId: visitId,
          actor: actor,
          at: checkIn.add(const Duration(minutes: 20)),
        ),
        isTrue,
      );
      final closed = await repository.findAttendanceVisitForDay(
        memberId: memberId,
        businessDate: DateTime(2025, 1, 5),
      );
      expect(closed?.checkoutType, 'manual');
      expect(
        closed!.checkOutAt!.isAtSameMomentAs(
          checkIn.add(const Duration(minutes: 20)),
        ),
        isTrue,
      );
      expect(await db.select(db.attendanceVisits).get(), hasLength(1));
    },
  );

  test(
    'manual checkout before deadline records the staff checkout time',
    () async {
      final memberId = await member();
      await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
      );
      final checkIn = DateTime.utc(2025, 1, 5, 10);
      final visitId = await repository.checkIn(
        memberId: memberId,
        instant: checkIn,
        businessDate: DateTime(2025, 1, 5),
        actor: actor,
        authorizedOverride: false,
      );
      expect(
        await repository.manualCheckout(
          visitId: visitId,
          actor: actor,
          at: checkIn.add(const Duration(minutes: 30)),
        ),
        isTrue,
      );
      final visit = await (db.select(
        db.attendanceVisits,
      )..where((v) => v.id.equals(visitId))).getSingle();
      expect(
        visit.checkOutAt!.isAtSameMomentAs(
          checkIn.add(const Duration(minutes: 30)),
        ),
        isTrue,
      );
      expect(visit.checkoutType, 'manual');

      final lateMemberId = await repository.createMember(
        actor: actor,
        memberCode: 'TG-1002',
        name: 'مشترك ثاني',
        phone: '01000000001',
        createdAt: now,
      );
      await repository.createSubscription(
        memberId: lateMemberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
      );
      final lateVisitId = await repository.checkIn(
        memberId: lateMemberId,
        instant: checkIn,
        businessDate: DateTime(2025, 1, 5),
        actor: actor,
        authorizedOverride: false,
      );
      await repository.manualCheckout(
        visitId: lateVisitId,
        actor: actor,
        at: checkIn.add(const Duration(minutes: 90)),
      );
      final lateVisit = await (db.select(
        db.attendanceVisits,
      )..where((v) => v.id.equals(lateVisitId))).getSingle();
      expect(
        lateVisit.checkOutAt!.isAtSameMomentAs(
          checkIn.add(const Duration(minutes: 60)),
        ),
        isTrue,
      );
      expect(lateVisit.checkoutType, 'auto_estimated');
    },
  );

  test(
    'cancellation preserves access until its effective instant and stops future access',
    () async {
      final memberId = await member();
      final subscriptionId = await repository.createSubscription(
        memberId: memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        startDate: DateTime(2025, 1, 1),
        now: now,
      );
      final effective = DateTime.utc(2025, 1, 5, 12);
      await repository.cancelSubscription(
        subscriptionId: subscriptionId,
        actor: actor,
        effectiveAt: effective,
        reason: 'طلب المشترك',
      );
      await repository.checkIn(
        memberId: memberId,
        instant: DateTime.utc(2025, 1, 5, 11),
        businessDate: DateTime(2025, 1, 5),
        actor: actor,
        authorizedOverride: false,
      );
      await expectLater(
        repository.checkIn(
          memberId: memberId,
          instant: DateTime.utc(2025, 1, 6, 8),
          businessDate: DateTime(2025, 1, 6),
          actor: actor,
          authorizedOverride: false,
        ),
        throwsStateError,
      );
    },
  );

  test(
    'expired attendance cannot be overridden until an approved reason exists',
    () async {
      final memberId = await member();
      await expectLater(
        repository.checkIn(
          memberId: memberId,
          instant: now,
          businessDate: DateTime(2025, 1, 5),
          actor: actor,
          authorizedOverride: true,
          overrideReasonCode: 'not_an_approved_reason',
        ),
        throwsStateError,
      );
    },
  );

  test(
    'attendance override permission is enforced by the repository',
    () async {
      final staff = await LocalAuthService(db, iterations: 10).provisionStaff(
        actor: owner,
        username: 'staff.attendance',
        displayName: 'Attendance Staff',
        password: 'long-test-passphrase',
        role: StaffRole.staff,
      );
      final memberId = await member();

      await expectLater(
        repository.checkIn(
          memberId: memberId,
          instant: now,
          businessDate: DateTime(2025, 1, 5),
          actor: staff.id,
          authorizedOverride: true,
          overrideReasonCode: 'expired_membership',
        ),
        throwsStateError,
      );
      expect(await db.select(db.attendanceVisits).get(), isEmpty);
    },
  );
}
