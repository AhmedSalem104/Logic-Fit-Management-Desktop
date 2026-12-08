import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late GymRepository repository;
  late String actor;
  late BusinessClock clock;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    actor = (await LocalAuthService(db, iterations: 1000).createFirstOwner(
      username: 'owner.dashboard',
      displayName: 'Dashboard Owner',
      password: 'dashboard-test-passphrase',
    )).id;
    repository = GymRepository(db);
    clock = BusinessClock();
  });

  tearDown(() async => db.close());

  test(
    'period aggregates use valid receipts, refunds, sales and attendance',
    () async {
      final firstDay = DateTime(2026, 11, 20);
      final firstDayStart = clock.cairoDayStartUtc(firstDay);
      final firstCollection = firstDayStart.add(const Duration(hours: 10));
      final registration = await repository.registerMember(
        actor: actor,
        name: 'Analytics Test Member',
        phone: '01012345678',
        registrationDate: firstDay,
        planCode: 'gym_only',
        membershipTypeCode: 'half_month',
        startDate: firstDay,
        now: firstCollection,
        initialPaymentMinor: 5000,
        paymentMethod: PaymentMethod.cash,
        collectedAt: firstCollection,
      );
      final cashPayment =
          (await (db.select(db.payments)..where(
                (row) => row.subscriptionId.equals(registration.subscriptionId),
              ))
              .getSingle());
      await repository.recordPayment(
        subscriptionId: registration.subscriptionId,
        actor: actor,
        amountMinor: 2000,
        method: PaymentMethod.transfer,
        paidAt: firstDayStart.add(const Duration(hours: 13)),
      );
      await repository.refund(
        paymentId: cashPayment.id,
        actor: actor,
        amountMinor: 1000,
        method: PaymentMethod.cash,
        reason: 'dashboard aggregate test',
        refundedAt: firstDayStart.add(const Duration(hours: 14)),
        authorized: true,
      );

      final firstVisit = await repository.checkIn(
        memberId: registration.memberId,
        instant: firstDayStart.add(const Duration(hours: 9)),
        businessDate: firstDay,
        actor: actor,
        authorizedOverride: false,
      );
      await repository.manualCheckout(
        visitId: firstVisit,
        actor: actor,
        at: firstDayStart.add(const Duration(hours: 9, minutes: 30)),
      );

      final nextDay = DateTime(2026, 11, 21);
      final renewalAt = clock
          .cairoDayStartUtc(nextDay)
          .add(const Duration(hours: 10));
      final renewalId = await repository.renew(
        memberId: registration.memberId,
        planCode: 'gym_cardio',
        membershipTypeCode: 'quarterly',
        actor: actor,
        renewalDate: nextDay,
        now: renewalAt,
      );
      final nextVisit = await repository.checkIn(
        memberId: registration.memberId,
        instant: renewalAt,
        businessDate: nextDay,
        actor: actor,
        authorizedOverride: false,
      );
      await repository.closeDueVisits(
        now: renewalAt.add(const Duration(minutes: 60)),
        systemActor: 'system:auto-checkout',
      );
      expect(renewalId, isNotEmpty);
      expect(nextVisit, isNotEmpty);

      final days = [firstDay, nextDay, DateTime(2026, 11, 22)]
          .map(
            (day) => (
              day: day,
              startUtc: clock.cairoDayStartUtc(day),
              nextDayStartUtc: clock.cairoNextDayStartUtc(day),
            ),
          )
          .toList();
      final analytics = await repository.getDashboardAnalytics(
        calendarDays: days,
        asOfDate: firstDay,
      );

      expect(analytics.days, hasLength(3));
      expect(analytics.days.first.cashMinor, 5000);
      expect(analytics.days.first.transferMinor, 2000);
      expect(analytics.days.first.refundsMinor, 1000);
      expect(analytics.days.first.netCollectionsMinor, 6000);
      expect(analytics.days.first.newSubscriptions, 1);
      expect(analytics.newSubscriptionSalesMinor, 18000);
      expect(analytics.days[1].renewals, 1);
      expect(analytics.renewalSalesMinor, 120000);
      expect(analytics.uniqueVisits, 1);
      expect(analytics.days.first.manualCheckouts, 1);
      expect(analytics.days[1].automaticCheckouts, 1);
      expect(analytics.planSales, hasLength(2));
      expect(analytics.typeSales, hasLength(2));
      expect(analytics.outstandingMembers.single.valueMinor, 132000);
      expect(
        analytics.recentCollections.first.date?.toUtc().isAtSameMomentAs(
          firstDayStart.add(const Duration(hours: 13)).toUtc(),
        ),
        isTrue,
        reason: 'Raw Drift timestamps must not be interpreted as milliseconds.',
      );
      expect(
        analytics.recentRenewals.single.date?.toUtc().isAtSameMomentAs(
          renewalAt.toUtc(),
        ),
        isTrue,
      );
    },
  );

  test('empty days do not fabricate subscriptions or chart data', () async {
    final start = DateTime(2026, 11, 21);
    final days = [start, start.add(const Duration(days: 1))]
        .map(
          (day) => (
            day: day,
            startUtc: clock.cairoDayStartUtc(day),
            nextDayStartUtc: clock.cairoNextDayStartUtc(day),
          ),
        )
        .toList();

    final analytics = await repository.getDashboardAnalytics(
      calendarDays: days,
      asOfDate: start,
    );

    expect(
      analytics.days.every(
        (day) =>
            day.cashMinor == 0 &&
            day.transferMinor == 0 &&
            day.refundsMinor == 0 &&
            day.newSubscriptions == 0 &&
            day.renewals == 0 &&
            day.newSalesMinor == 0 &&
            day.renewalSalesMinor == 0 &&
            day.attendanceVisits == 0 &&
            day.manualCheckouts == 0 &&
            day.automaticCheckouts == 0 &&
            day.overrides == 0,
      ),
      isTrue,
    );
    expect(analytics.planSales, isEmpty);
    expect(analytics.typeSales, isEmpty);
    expect(analytics.uniqueVisits, 0);
    expect(analytics.expiringMembers, isEmpty);
    expect(analytics.outstandingMembers, isEmpty);
    expect(analytics.recentRenewals, isEmpty);
    expect(analytics.recentCollections, isEmpty);
  });

  test(
    'dashboard current membership counts include today and exclude future renewal from expired',
    () async {
      final today = DateTime(2026, 11, 22);
      final now = clock.cairoDayStartUtc(today).add(const Duration(hours: 8));
      final member = await repository.registerMember(
        actor: actor,
        name: 'Future Renewal Member',
        phone: '01022223333',
        registrationDate: today,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: DateTime(2026, 7, 1),
        now: now,
      );
      // The initial subscription expired before today. A booked future renewal
      // must not cause the member to be reported as expired.
      await repository.renew(
        memberId: member.memberId,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        actor: actor,
        renewalDate: today,
        now: now,
        authorizedStartDate: DateTime(2026, 11, 25),
        authorizedDateChange: true,
      );
      final summary = await repository.getDashboardSummary(
        businessDate: today,
        nowUtc: now,
        dayStartUtc: clock.cairoDayStartUtc(today),
        nextDayStartUtc: clock.cairoNextDayStartUtc(today),
      );
      expect(summary.expiredMembers, 0);
      expect(summary.unsubscribedMembers, 1);
      expect(summary.withoutActiveMemberships, 1);
    },
  );

  test(
    'membership activation and freezing use the Cairo business date at UTC midnight boundaries',
    () async {
      final now = DateTime.utc(2026, 11, 21, 23, 30);
      final cairoToday = clock.cairoDate(now);
      expect(cairoToday, DateTime(2026, 11, 22));
      final created = await repository.registerMember(
        actor: actor,
        name: 'Cairo Midnight Member',
        phone: '01044445555',
        registrationDate: cairoToday,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: cairoToday,
        now: now,
      );
      final subscription = await (db.select(
        db.subscriptions,
      )..where((row) => row.id.equals(created.subscriptionId))).getSingle();
      expect(subscription.status, 'active');

      await repository.createFreeze(
        memberId: created.memberId,
        subscriptionId: created.subscriptionId,
        startDate: cairoToday,
        endDate: cairoToday.add(const Duration(days: 2)),
        today: now,
        actor: actor,
      );
      expect(
        await (db.select(
          db.membershipFreezes,
        )..where((row) => row.memberId.equals(created.memberId))).get(),
        hasLength(1),
      );
    },
  );

  test(
    'SQLite dashboard aggregates remain bounded with 2,000 members',
    () async {
      final today = DateTime(2026, 11, 22);
      final now = clock.cairoDayStartUtc(today).add(const Duration(hours: 8));
      await db.batch((batch) {
        batch.insertAll(
          db.members,
          List.generate(
            2000,
            (index) => MembersCompanion.insert(
              id: 'large-member-$index',
              memberCode: 'TG-LARGE-${index.toString().padLeft(6, '0')}',
              name: 'Seeded Member $index',
              phone: '010${index.toString().padLeft(8, '0')}',
              createdAt: now,
            ),
          ),
        );
      });
      final timer = Stopwatch()..start();
      final summary = await repository.getDashboardSummary(
        businessDate: today,
        nowUtc: now,
        dayStartUtc: clock.cairoDayStartUtc(today),
        nextDayStartUtc: clock.cairoNextDayStartUtc(today),
      );
      final analytics = await repository.getDashboardAnalytics(
        calendarDays: [
          (
            day: today,
            startUtc: clock.cairoDayStartUtc(today),
            nextDayStartUtc: clock.cairoNextDayStartUtc(today),
          ),
        ],
        asOfDate: today,
      );
      timer.stop();
      expect(summary.totalMembers, 2000);
      expect(summary.unsubscribedMembers, 2000);
      expect(analytics.days, hasLength(1));
      expect(analytics.uniqueVisits, 0);
      expect(timer.elapsed, lessThan(const Duration(seconds: 10)));
      final indexes = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
          .get();
      expect(
        indexes.map((row) => row.read<String>('name')),
        contains('payments_reporting_paid_at_idx'),
      );
    },
  );

  test(
    'current expiring-member alert horizon is configurable independently of period',
    () async {
      final today = DateTime(2026, 11, 20);
      final now = clock.cairoDayStartUtc(today).add(const Duration(hours: 8));
      await repository.registerMember(
        actor: actor,
        name: 'Expiring In Ten Days',
        phone: '01033334444',
        registrationDate: today,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: DateTime(2026, 10, 31),
        now: now,
      );
      final day = (
        day: today,
        startUtc: clock.cairoDayStartUtc(today),
        nextDayStartUtc: clock.cairoNextDayStartUtc(today),
      );
      final sevenDayWindow = await repository.getDashboardAnalytics(
        calendarDays: [day],
        asOfDate: today,
        expiringWithinDays: 7,
      );
      final fourteenDayWindow = await repository.getDashboardAnalytics(
        calendarDays: [day],
        asOfDate: today,
        expiringWithinDays: 14,
      );
      expect(sevenDayWindow.expiringMembers, isEmpty);
      expect(fourteenDayWindow.expiringMembers, hasLength(1));
      expect(
        fourteenDayWindow.expiringMembers.single.name,
        'Expiring In Ten Days',
      );
    },
  );
}
