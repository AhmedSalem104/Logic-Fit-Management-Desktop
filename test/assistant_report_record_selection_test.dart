import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/navigation/navigation_service.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/features/reports/presentation/reports_screen.dart';
import 'package:top_gym_app/features/sessions/data/sessions_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:uuid/uuid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'all assistant-searchable report types open only the selected report row',
    (tester) async {
      tester.view.physicalSize = const Size(1500, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final auth = LocalAuthService(database, iterations: 1000);
      final owner = await auth.createFirstOwner(
        username: 'assistant.report.selection',
        displayName: 'Assistant Report Selection Owner',
        password: 'assistant-report-selection-passphrase',
      );
      final gym = GymRepository(database, actorId: owner.id);
      final clock = BusinessClock();
      final now = DateTime.utc(2026, 12, 1, 10);
      final day = DateTime(2026, 12, 1);
      for (var index = 0; index < 2; index++) {
        final result = await gym.registerMember(
          actor: owner.id,
          name: 'Assistant report member ${index + 1}',
          phone: '0100000002${index + 1}',
          registrationDate: day,
          planCode: 'gym_only',
          membershipTypeCode: 'monthly',
          startDate: day,
          now: now,
          initialPaymentMinor: 10000,
          paymentMethod: PaymentMethod.cash,
          collectedAt: now,
        );
        final payment =
            await (database.select(database.payments)..where(
                  (row) => row.subscriptionId.equals(result.subscriptionId),
                ))
                .getSingle();
        await gym.refund(
          paymentId: payment.id,
          actor: owner.id,
          amountMinor: 1000,
          method: PaymentMethod.cash,
          reason: 'Assistant exact report test',
          refundedAt: now,
          authorized: true,
        );
        await gym.adjustBalance(
          subscriptionId: result.subscriptionId,
          actor: owner.id,
          amountMinor: 500,
          waiver: true,
          authorized: true,
          reason: 'Assistant exact report test',
          at: now,
        );
        final visitId = await gym.checkIn(
          memberId: result.memberId,
          instant: now.add(Duration(minutes: index)),
          businessDate: day,
          actor: owner.id,
          authorizedOverride: false,
        );
        await gym.manualCheckout(
          visitId: visitId,
          actor: owner.id,
          at: now.add(Duration(minutes: 20 + index)),
        );
        await gym.createFreeze(
          memberId: result.memberId,
          subscriptionId: result.subscriptionId,
          startDate: day,
          endDate: day.add(const Duration(days: 2)),
          today: now,
          actor: owner.id,
        );
      }

      final sessions = SessionsRepository(
        database,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      );
      final planId =
          (await database.select(database.membershipPlans).get()).first.id;
      await sessions.savePrice(
        planId: planId,
        priceMinor: 0,
        active: true,
        makeDefault: true,
      );
      final priceId = (await sessions.prices()).first['price_id'] as String;
      for (var index = 0; index < 2; index++) {
        await sessions.register(
          operationId: const Uuid().v4(),
          priceId: priceId,
          expectedPriceMinor: 0,
          collectedMinor: 0,
          receiptConfirmed: true,
          actualVisit: false,
          name: 'Assistant session ${index + 1}',
        );
      }

      final kinds = <GymReportKind>[
        GymReportKind.attendance,
        GymReportKind.sessions,
        GymReportKind.freezes,
        GymReportKind.subscriptions,
        GymReportKind.collections,
        GymReportKind.refunds,
        GymReportKind.adjustments,
        GymReportKind.balances,
      ];
      for (var index = 0; index < kinds.length; index++) {
        final kind = kinds[index];
        final candidates = await gym.readReport(
          GymReportFilter(kind: kind, pageSize: 50),
          actor: owner.id,
        );
        expect(
          candidates.rows.length,
          greaterThanOrEqualTo(2),
          reason: kind.name,
        );
        final target = candidates.rows.first;
        final other = candidates.rows.firstWhere((row) => row.id != target.id);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWith((ref) => database),
              gymRepositoryProvider.overrideWith((ref) => gym),
              sessionsRepositoryProvider.overrideWith((ref) => sessions),
              localAuthServiceProvider.overrideWith((ref) => auth),
              businessClockProvider.overrideWith((ref) => clock),
            ],
            child: MaterialApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: ReportsScreen(
                    actorId: owner.id,
                    canManageFinance: true,
                    permissions: owner.permissionCodes,
                    assistantRecordSelection: AssistantRecordSelection(
                      id: target.id,
                      entityType: 'report:${kind.name}',
                      reportKind: kind,
                      requestId: 100 + index,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        for (var tick = 0; tick < 12; tick++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 25));
        }
        expect(
          find.byKey(ValueKey('report-row-${target.id}')),
          findsOneWidget,
          reason: '${kind.name} must display the selected stable record ID',
        );
        expect(
          find.byKey(ValueKey('report-row-${other.id}')),
          findsNothing,
          reason: '${kind.name} must exclude the unselected report record',
        );
        expect(tester.takeException(), isNull, reason: kind.name);
      }
    },
  );
}
