import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/calendar_rules.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late GymRepository repository;
  late String ownerId;
  late BusinessClock clock;
  late DateTime now;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    repository = GymRepository(db);
    clock = BusinessClock();
    now = DateTime.now().toUtc();
    ownerId = (await LocalAuthService(db, iterations: 1000).createFirstOwner(
      username: 'dashboard.owner',
      displayName: 'Dashboard Owner',
      password: 'dashboard-test-password',
    )).id;
  });

  tearDown(() => db.close());

  test(
    'SQL aggregates reconcile membership, finance and attendance KPIs',
    () async {
      final day = dateOnly(clock.cairoDate(now));
      final registration = await repository.registerMember(
        actor: ownerId,
        name: 'Dashboard Member',
        phone: '01012345678',
        registrationDate: day,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: day,
        now: now,
        initialPaymentMinor: 10000,
        paymentMethod: PaymentMethod.cash,
        collectedAt: now,
      );
      final subscription = (await db.select(db.subscriptions).get()).single;
      final transferReceipt = await repository.recordPayment(
        subscriptionId: subscription.id,
        actor: ownerId,
        amountMinor: 10000,
        method: PaymentMethod.transfer,
        paidAt: now,
      );
      await repository.refund(
        paymentId: transferReceipt,
        actor: ownerId,
        amountMinor: 2500,
        method: PaymentMethod.cash,
        reason: 'Dashboard aggregate test',
        refundedAt: now,
        authorized: true,
      );
      await repository.checkIn(
        memberId: registration.memberId,
        instant: now,
        businessDate: day,
        actor: ownerId,
        authorizedOverride: false,
      );

      final summary = await repository.getDashboardSummary(
        businessDate: day,
        nowUtc: now,
        dayStartUtc: clock.cairoDayStartUtc(day),
        nextDayStartUtc: clock.cairoNextDayStartUtc(day),
      );

      expect(summary.totalMembers, 1);
      expect(summary.activeMembers, 1);
      expect(summary.expiringMembers, 0);
      expect(summary.expiredMembers, 0);
      expect(summary.frozenMembers, 0);
      expect(summary.cashReceiptsMinor, 10000);
      expect(summary.transferReceiptsMinor, 10000);
      expect(summary.cashRefundsMinor, 2500);
      expect(summary.transferRefundsMinor, 0);
      expect(summary.refundsMinor, 2500);
      expect(summary.netCollectionsMinor, 17500);
      expect(summary.outstandingMinor, 17500);
      expect(summary.visitsToday, 1);
      expect(summary.insideNow, 1);
      expect(summary.pendingSyncOperations, greaterThan(0));
      expect(summary.repairRequiredOperations, 0);
      expect(summary.latestSuccessfulSyncAt, isNull);
    },
  );
}
