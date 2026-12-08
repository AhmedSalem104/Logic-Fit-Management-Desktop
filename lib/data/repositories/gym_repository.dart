import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/business_clock.dart';
import '../../domain/calendar_rules.dart';
import '../../domain/money_rules.dart';
import '../../domain/phone_validation_service.dart';
import '../../security/app_permission_catalog.dart';
import '../../features/branches/domain/branch_authorization_service.dart';
import '../../features/branches/domain/branch_constants.dart';
import '../local/app_database.dart';
import '../local/outbox_sequence_allocator.dart';
import '../../features/reports/domain/gym_report.dart';

part 'gym_reports.dart';

class DuplicateMemberPhoneException implements Exception {
  const DuplicateMemberPhoneException();

  @override
  String toString() => 'duplicate member phone';
}

class PackagePriceEntry {
  const PackagePriceEntry({
    required this.plan,
    required this.type,
    required this.price,
  });

  final MembershipPlan plan;
  final MembershipType type;
  final PlanPrice price;
}

class AttendanceOverrideOption {
  const AttendanceOverrideOption({required this.code, required this.labelAr});

  final String code;
  final String labelAr;
}

class MemberSummary {
  const MemberSummary({
    required this.member,
    required this.latestSubscription,
    required this.currentSubscription,
    required this.status,
    required this.paidMinor,
    required this.outstandingMinor,
    required this.freezesUsed,
    this.photoPath,
  });

  final Member member;
  final Subscription? latestSubscription;
  final Subscription? currentSubscription;
  final String status;
  final int paidMinor;
  final int outstandingMinor;
  final int freezesUsed;
  final String? photoPath;
}

/// Minimal branch-scoped data needed to display a subscription search result.
class AssistantSubscriptionMatch {
  const AssistantSubscriptionMatch({
    required this.subscription,
    required this.member,
  });

  final Subscription subscription;
  final Member member;
}

class DashboardSummary {
  const DashboardSummary({
    required this.totalMembers,
    required this.activeMembers,
    required this.expiringMembers,
    required this.expiredMembers,
    required this.frozenMembers,
    required this.unsubscribedMembers,
    required this.cashReceiptsMinor,
    required this.transferReceiptsMinor,
    this.walletReceiptsMinor = 0,
    required this.cashRefundsMinor,
    required this.transferRefundsMinor,
    this.expensesMinor = 0,
    this.walletRefundsMinor = 0,
    required this.outstandingMinor,
    required this.visitsToday,
    required this.insideNow,
    required this.pendingSyncOperations,
    required this.repairRequiredOperations,
    required this.latestSuccessfulSyncAt,
  });

  final int totalMembers;
  final int activeMembers;
  final int expiringMembers;
  final int expiredMembers;
  final int frozenMembers;
  final int unsubscribedMembers;
  final int cashReceiptsMinor;
  final int transferReceiptsMinor;
  final int walletReceiptsMinor, walletRefundsMinor;
  final int cashRefundsMinor;
  final int transferRefundsMinor;
  final int expensesMinor;
  final int outstandingMinor;
  final int visitsToday;
  final int insideNow;
  final int pendingSyncOperations;
  final int repairRequiredOperations;
  final DateTime? latestSuccessfulSyncAt;

  int get refundsMinor =>
      cashRefundsMinor + transferRefundsMinor + walletRefundsMinor;
  int get receiptsMinor =>
      cashReceiptsMinor + transferReceiptsMinor + walletReceiptsMinor;
  int get netCollectionsMinor => receiptsMinor - refundsMinor - expensesMinor;
  int get withoutActiveMemberships => totalMembers - activeMembers;
}

class DashboardDailyAnalytics {
  const DashboardDailyAnalytics({
    required this.day,
    required this.cashMinor,
    required this.transferMinor,
    this.walletMinor = 0,
    required this.refundsMinor,
    this.expensesMinor = 0,
    required this.newSubscriptions,
    required this.renewals,
    required this.newSalesMinor,
    required this.renewalSalesMinor,
    required this.attendanceVisits,
    required this.manualCheckouts,
    required this.automaticCheckouts,
    required this.overrides,
  });

  final DateTime day;
  final int cashMinor;
  final int transferMinor;
  final int walletMinor;
  final int refundsMinor;
  final int expensesMinor;
  final int newSubscriptions;
  final int renewals;
  final int newSalesMinor;
  final int renewalSalesMinor;
  final int attendanceVisits;
  final int manualCheckouts;
  final int automaticCheckouts;
  final int overrides;

  int get netCollectionsMinor =>
      cashMinor + transferMinor + walletMinor - refundsMinor - expensesMinor;
}

class DashboardBreakdown {
  const DashboardBreakdown({
    required this.label,
    required this.count,
    required this.salesMinor,
  });

  final String label;
  final int count;
  final int salesMinor;
}

class DashboardMemberAlert {
  const DashboardMemberAlert({
    required this.memberId,
    required this.name,
    required this.memberCode,
    required this.valueMinor,
    this.date,
    this.description,
    this.photoPath,
  });

  final String memberId;
  final String name;
  final String memberCode;
  final int valueMinor;
  final DateTime? date;
  final String? description;
  final String? photoPath;
}

class DashboardAnalytics {
  const DashboardAnalytics({
    required this.days,
    required this.planSales,
    required this.typeSales,
    required this.uniqueVisits,
    required this.expiringMembers,
    required this.outstandingMembers,
    required this.recentRenewals,
    required this.recentCollections,
  });

  final List<DashboardDailyAnalytics> days;
  final List<DashboardBreakdown> planSales;
  final List<DashboardBreakdown> typeSales;
  final int uniqueVisits;
  final List<DashboardMemberAlert> expiringMembers;
  final List<DashboardMemberAlert> outstandingMembers;
  final List<DashboardMemberAlert> recentRenewals;
  final List<DashboardMemberAlert> recentCollections;

  int get cashMinor => days.fold(0, (sum, item) => sum + item.cashMinor);
  int get transferMinor =>
      days.fold(0, (sum, item) => sum + item.transferMinor);
  int get walletMinor => days.fold(0, (sum, item) => sum + item.walletMinor);
  int get refundsMinor => days.fold(0, (sum, item) => sum + item.refundsMinor);
  int get expensesMinor =>
      days.fold(0, (sum, item) => sum + item.expensesMinor);
  int get netCollectionsMinor =>
      cashMinor + transferMinor + walletMinor - refundsMinor - expensesMinor;
  int get newSubscriptions =>
      days.fold(0, (sum, item) => sum + item.newSubscriptions);
  int get renewals => days.fold(0, (sum, item) => sum + item.renewals);
  int get newSubscriptionSalesMinor =>
      days.fold(0, (sum, item) => sum + item.newSalesMinor);
  int get renewalSalesMinor =>
      days.fold(0, (sum, item) => sum + item.renewalSalesMinor);
  int get attendanceVisits =>
      days.fold(0, (sum, item) => sum + item.attendanceVisits);
  int get manualCheckouts =>
      days.fold(0, (sum, item) => sum + item.manualCheckouts);
  int get automaticCheckouts =>
      days.fold(0, (sum, item) => sum + item.automaticCheckouts);
  int get overrides => days.fold(0, (sum, item) => sum + item.overrides);
}

class MemberDetails {
  const MemberDetails({
    required this.member,
    required this.subscriptions,
    required this.payments,
    required this.refunds,
    required this.adjustments,
    required this.freezes,
    required this.attendance,
    this.photoPath,
  });

  final Member member;
  final List<Subscription> subscriptions;
  final List<Payment> payments;
  final List<Refund> refunds;
  final List<FinancialAdjustment> adjustments;
  final List<MembershipFreeze> freezes;
  final List<AttendanceVisit> attendance;
  final String? photoPath;
}

class GymRepository {
  GymRepository(
    this.db, {
    this.branchId = BranchBootstrap.mainId,
    this.actorId,
    Uuid? uuid,
    BusinessClock? businessClock,
  }) : _uuid = uuid ?? const Uuid(),
       _businessClock = businessClock ?? BusinessClock();

  final AppDatabase db;
  final String branchId;
  final String? actorId;
  final Uuid _uuid;
  final BusinessClock _businessClock;

  String _id() => _uuid.v4();
  DateTime _instant(DateTime value) => value.toUtc();

  Future<List<AttendanceOverrideOption>> listAttendanceOverrideOptions() async {
    final rows =
        await (db.select(db.attendanceOverrideReasons)
              ..where((reason) => reason.enabled.equals(true))
              ..orderBy([(reason) => OrderingTerm.asc(reason.sortOrder)]))
            .get();
    return rows
        .map(
          (row) =>
              AttendanceOverrideOption(code: row.code, labelAr: row.labelAr),
        )
        .toList(growable: false);
  }

  Future<List<BranchSection>> listAssignableMemberSections() async {
    await _requireContextAccess();
    return (db.select(db.branchSections)
          ..where(
            (section) =>
                section.branchId.equals(branchId) &
                section.isEnabled.equals(true),
          )
          ..orderBy([(section) => OrderingTerm.asc(section.code)]))
        .get();
  }

  Future<int> requeueRepairRequiredOutbox({required String actor}) async {
    await _requirePermission(actor, AppPermissionCatalog.syncRepair);
    return db.transaction(() async {
      final failed = await (db.select(
        db.syncOutbox,
      )..where((row) => row.state.equals('repair_required'))).get();
      final now = DateTime.now().toUtc();
      for (final operation in failed) {
        await (db.update(
          db.syncOutbox,
        )..where((row) => row.operationId.equals(operation.operationId))).write(
          const SyncOutboxCompanion(
            state: Value('pending'),
            attempts: Value(0),
            nextAttemptAt: Value(null),
            acknowledgedAt: Value(null),
          ),
        );
        await db
            .into(db.auditLogs)
            .insert(
              AuditLogsCompanion.insert(
                id: _id(),
                actorId: actor,
                action: 'retry',
                entityType: 'sync_outbox',
                entityId: operation.operationId,
                priorStateJson: const Value('{"state":"repair_required"}'),
                nextStateJson: '{"state":"pending","attempts":0}',
                at: now,
              ),
            );
      }
      return failed.length;
    });
  }

  /// Returns dashboard KPIs from SQLite aggregates rather than loading entire
  /// member, payment, and attendance tables into the Flutter layer.
  Future<DashboardSummary> getDashboardSummary({
    required DateTime businessDate,
    required DateTime nowUtc,
    required DateTime dayStartUtc,
    required DateTime nextDayStartUtc,
  }) async {
    await _requireContextAccess();
    final day = dateOnly(businessDate).toIso8601String().substring(0, 10);
    final expiringThrough = dateOnly(
      businessDate.add(const Duration(days: 7)),
    ).toIso8601String().substring(0, 10);
    final memberCounts = await db
        .customSelect(
          '''
          WITH eligible_subscriptions AS (
            SELECT * FROM subscriptions
            WHERE branch_id = ? AND start_date <= ? AND end_date_inclusive >= ?
              AND (status <> 'cancelled' OR cancelled_effective_at > ?)
          ), member_states AS (
            SELECT m.id,
              (SELECT s.end_date_inclusive FROM eligible_subscriptions s
                WHERE s.member_id = m.id
                ORDER BY s.start_date DESC, s.created_at DESC LIMIT 1) AS current_end,
              EXISTS (
                SELECT 1 FROM membership_freezes f
                WHERE f.branch_id = ? AND f.member_id = m.id AND f.status = 'active'
                  AND f.start_date <= ? AND f.end_date >= ?
              ) AS is_frozen,
              EXISTS (
                SELECT 1 FROM subscriptions h WHERE h.branch_id = ? AND h.member_id = m.id
              ) AS has_history,
              EXISTS (
                SELECT 1 FROM subscriptions future
                WHERE future.branch_id = ? AND future.member_id = m.id AND future.start_date > ?
                  AND future.status <> 'cancelled'
              ) AS has_future
            FROM members m WHERE m.branch_id = ? AND m.archived_at IS NULL
          )
          SELECT count(*) AS total_members,
            coalesce(sum(CASE WHEN current_end IS NOT NULL AND is_frozen = 0
              AND current_end >= ? THEN 1 ELSE 0 END), 0) AS active_members,
            coalesce(sum(CASE WHEN current_end IS NOT NULL AND is_frozen = 0
              AND current_end >= ? AND current_end <= ? THEN 1 ELSE 0 END), 0)
              AS expiring_members,
            coalesce(sum(CASE WHEN current_end IS NOT NULL AND is_frozen = 1
              THEN 1 ELSE 0 END), 0) AS frozen_members,
            coalesce(sum(CASE WHEN current_end IS NULL AND has_history = 1
              AND has_future = 0 THEN 1 ELSE 0 END), 0) AS expired_members,
            coalesce(sum(CASE WHEN current_end IS NULL
              THEN 1 ELSE 0 END), 0) AS unsubscribed_members
          FROM member_states
          ''',
          variables: [
            Variable.withString(branchId),
            Variable.withString(day),
            Variable.withString(day),
            Variable<DateTime>(nowUtc.toUtc()),
            Variable.withString(branchId),
            Variable.withString(day),
            Variable.withString(day),
            Variable.withString(branchId),
            Variable.withString(branchId),
            Variable.withString(day),
            Variable.withString(branchId),
            Variable.withString(day),
            Variable.withString(day),
            Variable.withString(expiringThrough),
          ],
        )
        .getSingle();

    final receipts = await db
        .customSelect(
          '''
          SELECT
            coalesce(sum(CASE WHEN method = 'cash' THEN amount_minor ELSE 0 END), 0)
              AS cash_minor,
            coalesce(sum(CASE WHEN method = 'transfer' THEN amount_minor ELSE 0 END), 0)
              AS transfer_minor,
            coalesce(sum(CASE WHEN method = 'wallet' THEN amount_minor ELSE 0 END),0) AS wallet_minor
          FROM logic_collections
          WHERE branch_id = ? AND voided_at IS NULL AND paid_at >= ? AND paid_at < ?
          ''',
          variables: [
            Variable.withString(branchId),
            Variable<DateTime>(dayStartUtc.toUtc()),
            Variable<DateTime>(nextDayStartUtc.toUtc()),
          ],
        )
        .getSingle();
    final refunds = await db
        .customSelect(
          '''
          SELECT
            coalesce(sum(CASE WHEN method = 'cash' THEN amount_minor ELSE 0 END), 0)
              AS cash_minor,
            coalesce(sum(CASE WHEN method = 'transfer' THEN amount_minor ELSE 0 END), 0)
              AS transfer_minor,
            coalesce(sum(CASE WHEN method = 'wallet' THEN amount_minor ELSE 0 END),0) AS wallet_minor
          FROM logic_refunds
          WHERE branch_id = ? AND refunded_at >= ? AND refunded_at < ?
          ''',
          variables: [
            Variable.withString(branchId),
            Variable<DateTime>(dayStartUtc.toUtc()),
            Variable<DateTime>(nextDayStartUtc.toUtc()),
          ],
        )
        .getSingle();
    final expenses = await db
        .customSelect(
          '''SELECT coalesce(sum(amount_minor),0) expenses_minor
        FROM expenses WHERE branch_id=? AND voided_at IS NULL
        AND expense_at>=? AND expense_at<?''',
          variables: [
            Variable.withString(branchId),
            Variable<int>(dayStartUtc.toUtc().millisecondsSinceEpoch),
            Variable<int>(nextDayStartUtc.toUtc().millisecondsSinceEpoch),
          ],
        )
        .getSingle();
    final balance = await db
        .customSelect(
          '''
          WITH subscription_balances AS (
            SELECT s.final_price_minor
              + coalesce((SELECT sum(a.amount_minor) FROM financial_adjustments a
                WHERE a.subscription_id = s.id AND a.type = 'charge'), 0)
              - coalesce((SELECT sum(p.amount_minor) FROM payments p
                WHERE p.subscription_id = s.id AND p.voided_at IS NULL), 0)
              + coalesce((SELECT sum(r.amount_minor) FROM refunds r
                JOIN payments p ON p.id = r.payment_id
                WHERE r.subscription_id = s.id AND p.voided_at IS NULL), 0)
              - coalesce((SELECT sum(a.amount_minor) FROM financial_adjustments a
                WHERE a.subscription_id = s.id AND a.type = 'waiver'), 0)
              AS amount_minor
            FROM subscriptions s WHERE s.branch_id = ?
          )
          SELECT coalesce(sum(max(0, amount_minor)), 0) AS outstanding_minor
          FROM subscription_balances
          ''',
          variables: [Variable.withString(branchId)],
        )
        .getSingle();
    final attendance = await db
        .customSelect(
          '''
          SELECT count(*) AS visits_today,
            coalesce(sum(CASE WHEN check_out_at IS NULL THEN 1 ELSE 0 END), 0)
              AS inside_now
          FROM attendance_visits WHERE branch_id = ? AND business_date = ?
          ''',
          variables: [Variable.withString(branchId), Variable.withString(day)],
        )
        .getSingle();
    final sync = await db.customSelect('''
          SELECT
            coalesce(sum(CASE WHEN state = 'pending' THEN 1 ELSE 0 END), 0)
              AS pending_count,
            coalesce(sum(CASE WHEN state = 'repair_required' THEN 1 ELSE 0 END), 0)
              AS repair_count,
            max(acknowledged_at) AS latest_sync
          FROM sync_outbox
          ''').getSingle();

    return DashboardSummary(
      totalMembers: memberCounts.read<int>('total_members'),
      activeMembers: memberCounts.read<int>('active_members'),
      expiringMembers: memberCounts.read<int>('expiring_members'),
      expiredMembers: memberCounts.read<int>('expired_members'),
      frozenMembers: memberCounts.read<int>('frozen_members'),
      unsubscribedMembers: memberCounts.read<int>('unsubscribed_members'),
      cashReceiptsMinor: receipts.read<int>('cash_minor'),
      transferReceiptsMinor: receipts.read<int>('transfer_minor'),
      walletReceiptsMinor: receipts.read<int>('wallet_minor'),
      cashRefundsMinor: refunds.read<int>('cash_minor'),
      transferRefundsMinor: refunds.read<int>('transfer_minor'),
      expensesMinor: expenses.read<int>('expenses_minor'),
      walletRefundsMinor: refunds.read<int>('wallet_minor'),
      outstandingMinor: balance.read<int>('outstanding_minor'),
      visitsToday: attendance.read<int>('visits_today'),
      insideNow: attendance.read<int>('inside_now'),
      pendingSyncOperations: sync.read<int>('pending_count'),
      repairRequiredOperations: sync.read<int>('repair_count'),
      latestSuccessfulSyncAt: sync.read<DateTime?>('latest_sync'),
    );
  }

  /// Returns date-bucketed reporting data using SQLite aggregates. The caller
  /// supplies Cairo business-day UTC boundaries so daylight-saving changes do
  /// not shift collections into the wrong calendar day.
  Future<DashboardAnalytics> getDashboardAnalytics({
    required List<({DateTime day, DateTime startUtc, DateTime nextDayStartUtc})>
    calendarDays,
    required DateTime asOfDate,
    int expiringWithinDays = 7,
  }) async {
    await _requireContextAccess();
    if (calendarDays.isEmpty) {
      throw ArgumentError.value(
        calendarDays,
        'calendarDays',
        'must not be empty',
      );
    }
    if (expiringWithinDays < 1 || expiringWithinDays > 366) {
      throw ArgumentError.value(
        expiringWithinDays,
        'expiringWithinDays',
        'must be between 1 and 366',
      );
    }
    final valuesSql = List.filled(
      calendarDays.length,
      '(?, ?, ?, ?, ?)',
    ).join(', ');
    final variables = <Variable<Object>>[];
    for (final item in calendarDays) {
      variables
        ..add(Variable.withString(_dateKey(dateOnly(item.day))))
        ..add(Variable<DateTime>(item.startUtc.toUtc()))
        ..add(Variable<DateTime>(item.nextDayStartUtc.toUtc()))
        ..add(Variable<int>(item.startUtc.toUtc().millisecondsSinceEpoch))
        ..add(
          Variable<int>(item.nextDayStartUtc.toUtc().millisecondsSinceEpoch),
        );
    }
    variables.addAll(List.generate(5, (_) => Variable.withString(branchId)));
    final dailyRows = await db.customSelect('''
          WITH calendar(day, start_utc, next_utc, start_ms, next_ms) AS (VALUES $valuesSql),
          payment_daily AS (
            SELECT c.day,
              coalesce(sum(CASE WHEN p.method = 'cash' THEN p.amount_minor ELSE 0 END), 0) cash_minor,
              coalesce(sum(CASE WHEN p.method = 'transfer' THEN p.amount_minor ELSE 0 END), 0) transfer_minor,
              coalesce(sum(CASE WHEN p.method = 'wallet' THEN p.amount_minor ELSE 0 END), 0) wallet_minor
            FROM calendar c LEFT JOIN logic_collections p
              ON p.paid_at >= c.start_utc AND p.paid_at < c.next_utc
              AND p.voided_at IS NULL AND p.branch_id = ?
            GROUP BY c.day
          ), refund_daily AS (
            SELECT c.day,
              coalesce(sum(CASE WHEN r.method = 'cash' THEN r.amount_minor ELSE 0 END), 0) cash_refunds,
              coalesce(sum(CASE WHEN r.method = 'transfer' THEN r.amount_minor ELSE 0 END), 0) transfer_refunds,
              coalesce(sum(CASE WHEN r.method = 'wallet' THEN r.amount_minor ELSE 0 END), 0) wallet_refunds
            FROM calendar c LEFT JOIN logic_refunds r
              ON r.refunded_at >= c.start_utc AND r.refunded_at < c.next_utc
              AND r.branch_id = ?
            GROUP BY c.day
          ), subscription_daily AS (
            SELECT c.day,
              coalesce(sum(CASE WHEN s.id IS NOT NULL AND s.previous_subscription_id IS NULL THEN 1 ELSE 0 END), 0) new_subscriptions,
              coalesce(sum(CASE WHEN s.id IS NOT NULL AND s.previous_subscription_id IS NOT NULL THEN 1 ELSE 0 END), 0) renewals,
              coalesce(sum(CASE WHEN s.previous_subscription_id IS NULL THEN s.final_price_minor ELSE 0 END), 0) new_sales_minor,
              coalesce(sum(CASE WHEN s.previous_subscription_id IS NOT NULL THEN s.final_price_minor ELSE 0 END), 0) renewal_sales_minor
            FROM calendar c LEFT JOIN subscriptions s
              ON s.created_at >= c.start_utc AND s.created_at < c.next_utc
              AND s.branch_id = ?
            GROUP BY c.day
          ), attendance_daily AS (
            SELECT c.day, count(v.id) visits,
              coalesce(sum(CASE WHEN v.check_out_at IS NOT NULL AND v.checkout_type = 'manual' THEN 1 ELSE 0 END), 0) manual_checkouts,
              coalesce(sum(CASE WHEN v.check_out_at IS NOT NULL AND v.checkout_type IN ('auto_estimated', 'automatic', 'auto') THEN 1 ELSE 0 END), 0) automatic_checkouts,
              coalesce(sum(CASE WHEN v.override_reason_code IS NOT NULL THEN 1 ELSE 0 END), 0) overrides
            FROM calendar c LEFT JOIN attendance_visits v
              ON v.business_date = c.day AND v.branch_id = ?
            GROUP BY c.day
          )
          SELECT c.day,
            p.cash_minor, p.transfer_minor,p.wallet_minor,
            r.cash_refunds + r.transfer_refunds+r.wallet_refunds refunds_minor,
            coalesce((SELECT sum(e.amount_minor) FROM expenses e
              WHERE e.branch_id=? AND e.voided_at IS NULL
                AND e.expense_at>=c.start_ms AND e.expense_at<c.next_ms),0) expenses_minor,
            s.new_subscriptions, s.renewals, s.new_sales_minor, s.renewal_sales_minor,
            a.visits, a.manual_checkouts, a.automatic_checkouts, a.overrides
          FROM calendar c
          JOIN payment_daily p ON p.day = c.day
          JOIN refund_daily r ON r.day = c.day
          JOIN subscription_daily s ON s.day = c.day
          JOIN attendance_daily a ON a.day = c.day
          ORDER BY c.day
          ''', variables: variables).get();
    int intValue(row, String column) => row.read<int>(column);
    final daily = dailyRows
        .map(
          (row) => DashboardDailyAnalytics(
            day: DateTime.parse(row.read<String>('day')),
            cashMinor: intValue(row, 'cash_minor'),
            transferMinor: intValue(row, 'transfer_minor'),
            walletMinor: intValue(row, 'wallet_minor'),
            refundsMinor: intValue(row, 'refunds_minor'),
            expensesMinor: intValue(row, 'expenses_minor'),
            newSubscriptions: intValue(row, 'new_subscriptions'),
            renewals: intValue(row, 'renewals'),
            newSalesMinor: intValue(row, 'new_sales_minor'),
            renewalSalesMinor: intValue(row, 'renewal_sales_minor'),
            attendanceVisits: intValue(row, 'visits'),
            manualCheckouts: intValue(row, 'manual_checkouts'),
            automaticCheckouts: intValue(row, 'automatic_checkouts'),
            overrides: intValue(row, 'overrides'),
          ),
        )
        .toList(growable: false);

    final firstDay = calendarDays.first;
    final lastDay = calendarDays.last;
    Future<List<DashboardBreakdown>> breakdown(String labelColumn) async {
      final rows = await db
          .customSelect(
            '''
            SELECT coalesce($labelColumn, '') label, count(*) count,
              coalesce(sum(final_price_minor), 0) sales_minor
            FROM subscriptions
            WHERE created_at >= ? AND created_at < ?
              AND branch_id = ?
            GROUP BY coalesce($labelColumn, '')
            ORDER BY count DESC, label
            ''',
            variables: [
              Variable<DateTime>(firstDay.startUtc.toUtc()),
              Variable<DateTime>(lastDay.nextDayStartUtc.toUtc()),
              Variable.withString(branchId),
            ],
          )
          .get();
      return rows
          .map(
            (row) => DashboardBreakdown(
              label: row.read<String>('label'),
              count: row.read<int>('count'),
              salesMinor: row.read<int>('sales_minor'),
            ),
          )
          .toList(growable: false);
    }

    final unique = await db
        .customSelect(
          '''
          SELECT count(DISTINCT member_id) unique_visits
          FROM attendance_visits WHERE branch_id = ? AND business_date >= ? AND business_date <= ?
          ''',
          variables: [
            Variable.withString(branchId),
            Variable.withString(_dateKey(dateOnly(firstDay.day))),
            Variable.withString(_dateKey(dateOnly(lastDay.day))),
          ],
        )
        .getSingle();

    final asOf = _dateKey(dateOnly(asOfDate));
    final expiringThrough = _dateKey(
      dateOnly(asOfDate.add(Duration(days: expiringWithinDays))),
    );
    final expiringRows = await db
        .customSelect(
          '''
          WITH candidates AS (
            SELECT s.member_id, s.id subscription_id, s.end_date_inclusive,
              s.plan_name_snapshot, s.membership_type_name_snapshot
            FROM subscriptions s
            WHERE s.branch_id = ? AND s.start_date <= ? AND s.end_date_inclusive >= ?
              AND s.end_date_inclusive <= ?
              AND (s.status <> 'cancelled' OR s.cancelled_effective_at > ?)
              AND NOT EXISTS (SELECT 1 FROM membership_freezes f
                WHERE f.branch_id = ? AND f.member_id = s.member_id AND f.status = 'active'
                  AND f.start_date <= ? AND f.end_date >= ?)
          )
          SELECT m.id member_id, m.name, m.member_code,
            (SELECT path FROM member_photos mp WHERE mp.member_id = m.id) photo_path,
            0 value_minor,
            min(c.end_date_inclusive) end_date,
            (SELECT c2.plan_name_snapshot || ' · ' || c2.membership_type_name_snapshot
              FROM candidates c2 WHERE c2.member_id = m.id
              ORDER BY c2.end_date_inclusive LIMIT 1) description
          FROM candidates c JOIN members m ON m.id = c.member_id
          WHERE m.archived_at IS NULL
          GROUP BY m.id
          ORDER BY end_date, m.name LIMIT 8
          ''',
          variables: [
            Variable.withString(branchId),
            Variable.withString(asOf),
            Variable.withString(asOf),
            Variable.withString(expiringThrough),
            Variable<DateTime>(DateTime.now().toUtc()),
            Variable.withString(branchId),
            Variable.withString(asOf),
            Variable.withString(asOf),
          ],
        )
        .get();
    final outstandingRows = await db
        .customSelect(
          '''
          WITH balances AS (
            SELECT s.member_id,
              sum(max(0, s.final_price_minor
                + coalesce((SELECT sum(a.amount_minor) FROM financial_adjustments a
                  WHERE a.subscription_id = s.id AND a.type = 'charge'), 0)
                - coalesce((SELECT sum(p.amount_minor) FROM payments p
                  WHERE p.subscription_id = s.id AND p.voided_at IS NULL), 0)
                + coalesce((SELECT sum(r.amount_minor) FROM refunds r
                  JOIN payments p ON p.id = r.payment_id
                  WHERE r.subscription_id = s.id AND p.voided_at IS NULL), 0)
                - coalesce((SELECT sum(a.amount_minor) FROM financial_adjustments a
                  WHERE a.subscription_id = s.id AND a.type = 'waiver'), 0))) amount_minor
            FROM subscriptions s WHERE s.branch_id = ? GROUP BY s.member_id
          )
          SELECT m.id member_id, m.name, m.member_code,
            (SELECT path FROM member_photos mp WHERE mp.member_id = m.id) photo_path,
            b.amount_minor
          FROM balances b JOIN members m ON m.id = b.member_id
          WHERE m.branch_id = ? AND m.archived_at IS NULL AND b.amount_minor > 0
          ORDER BY b.amount_minor DESC, m.name LIMIT 8
          ''',
          variables: [
            Variable.withString(branchId),
            Variable.withString(branchId),
          ],
        )
        .get();
    final renewalRows = await db
        .customSelect(
          '''
          SELECT m.id member_id, m.name, m.member_code,
            (SELECT path FROM member_photos mp WHERE mp.member_id = m.id) photo_path,
            s.final_price_minor,
            s.created_at, s.plan_name_snapshot, s.membership_type_name_snapshot
          FROM subscriptions s JOIN members m ON m.id = s.member_id
          WHERE s.previous_subscription_id IS NOT NULL
            AND s.branch_id = ?
            AND s.created_at >= ? AND s.created_at < ?
          ORDER BY s.created_at DESC LIMIT 6
          ''',
          variables: [
            Variable.withString(branchId),
            Variable<DateTime>(firstDay.startUtc.toUtc()),
            Variable<DateTime>(lastDay.nextDayStartUtc.toUtc()),
          ],
        )
        .get();
    final collectionRows = await db
        .customSelect(
          '''
          SELECT m.id member_id, m.name, m.member_code,
            (SELECT path FROM member_photos mp WHERE mp.member_id = m.id) photo_path,
            p.amount_minor,
            p.paid_at, p.method
          FROM payments p JOIN subscriptions s ON s.id = p.subscription_id
            JOIN members m ON m.id = s.member_id
          WHERE p.branch_id = ? AND p.voided_at IS NULL AND p.paid_at >= ? AND p.paid_at < ?
          ORDER BY p.paid_at DESC LIMIT 6
          ''',
          variables: [
            Variable.withString(branchId),
            Variable<DateTime>(firstDay.startUtc.toUtc()),
            Variable<DateTime>(lastDay.nextDayStartUtc.toUtc()),
          ],
        )
        .get();

    DashboardMemberAlert memberAlert(
      QueryRow row, {
      required String valueColumn,
      String? dateColumn,
      String? descriptionColumn,
    }) {
      // QueryRow.read applies Drift's DateTime storage converter. Reading the
      // raw SQLite integer as milliseconds shifts Unix-second values into 1970.
      final date = dateColumn == null ? null : row.read<DateTime>(dateColumn);
      return DashboardMemberAlert(
        memberId: row.read<String>('member_id'),
        name: row.read<String>('name'),
        memberCode: row.read<String>('member_code'),
        valueMinor: row.read<int>(valueColumn),
        date: date,
        description: descriptionColumn == null
            ? null
            : row.readNullable<String>(descriptionColumn),
        photoPath: row.readNullable<String>('photo_path'),
      );
    }

    return DashboardAnalytics(
      days: daily,
      planSales: await breakdown('plan_name_snapshot'),
      typeSales: await breakdown('membership_type_name_snapshot'),
      uniqueVisits: unique.read<int>('unique_visits'),
      expiringMembers: expiringRows
          .map(
            (row) => memberAlert(
              row,
              valueColumn: 'value_minor',
              descriptionColumn: 'description',
            ),
          )
          .toList(growable: false),
      outstandingMembers: outstandingRows
          .map((row) => memberAlert(row, valueColumn: 'amount_minor'))
          .toList(growable: false),
      recentRenewals: renewalRows
          .map(
            (row) => memberAlert(
              row,
              valueColumn: 'final_price_minor',
              dateColumn: 'created_at',
              descriptionColumn: 'plan_name_snapshot',
            ),
          )
          .toList(growable: false),
      recentCollections: collectionRows
          .map(
            (row) => memberAlert(
              row,
              valueColumn: 'amount_minor',
              dateColumn: 'paid_at',
              descriptionColumn: 'method',
            ),
          )
          .toList(growable: false),
    );
  }

  Future<LocalStaffAccount> _requireActiveStaff(String actor) async {
    if (actorId != null && actorId != actor) {
      throw StateError(
        'The operation actor does not match the active session.',
      );
    }
    final account =
        await (db.select(db.localStaffAccounts)
              ..where((row) => row.id.equals(actor) & row.enabled.equals(true)))
            .getSingleOrNull();
    if (account == null) {
      throw StateError('An authenticated local staff session is required.');
    }
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actor, branchId: branchId, write: true);
    return account;
  }

  Future<void> _requireContextAccess({bool write = false}) async {
    final userId = actorId;
    if (userId != null) {
      await BranchAuthorizationService(
        db,
      ).requireAccess(userId: userId, branchId: branchId, write: write);
    }
  }

  Future<void> _requirePermission(String actor, String permission) async {
    await _requireActiveStaff(actor);
    await PermissionAuthorizationService(db).require(actor, permission);
  }

  Future<void> _requireViewIfAuthenticated(String permission) async {
    final actor = actorId;
    if (actor != null) await _requirePermission(actor, permission);
  }

  Future<List<MemberSummary>> listMemberSummaries({
    required DateTime businessDate,
    bool includeArchived = false,
  }) async {
    await _requireContextAccess();
    await _requireViewIfAuthenticated(AppPermissionCatalog.membersView);
    final members =
        await (db.select(db.members)
              ..where(
                (m) =>
                    m.branchId.equals(branchId) &
                    (includeArchived
                        ? const Constant(true)
                        : m.archivedAt.isNull()),
              )
              ..orderBy([(m) => OrderingTerm.asc(m.name)]))
            .get();
    final branchSubscriptions = await (db.select(
      db.subscriptions,
    )..where((row) => row.branchId.equals(branchId))).get();
    final freezes = await (db.select(
      db.membershipFreezes,
    )..where((row) => row.branchId.equals(branchId))).get();
    final photos = await db.select(db.memberPhotos).get();
    final photoPaths = {for (final photo in photos) photo.memberId: photo.path};
    final day = dateOnly(businessDate);
    final result = <MemberSummary>[];
    for (final member in members) {
      final history =
          branchSubscriptions.where((s) => s.memberId == member.id).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final operational = history.where((s) {
        if (s.status == 'cancelled' &&
            (s.cancelledEffectiveAt == null ||
                !DateTime.now().toUtc().isBefore(s.cancelledEffectiveAt!))) {
          return false;
        }
        return !day.isBefore(s.startDate) && !day.isAfter(s.endDateInclusive);
      }).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));
      final memberFreezes = freezes
          .where((f) => f.memberId == member.id)
          .toList();
      final activeFreeze = memberFreezes.any(
        (f) =>
            f.status == 'active' &&
            !day.isBefore(f.startDate) &&
            !day.isAfter(f.endDate),
      );
      final current = operational.isEmpty ? null : operational.first;
      final latest = history.isEmpty ? null : history.first;
      final status = member.archivedAt != null
          ? 'archived'
          : activeFreeze
          ? 'frozen'
          : current != null
          ? current.endDateInclusive.difference(day).inDays <= 7
                ? 'expiring'
                : 'active'
          : history.isEmpty
          ? 'unsubscribed'
          : 'expired';
      var paid = 0;
      var balance = 0;
      if (latest != null) {
        final receipts = await (db.select(
          db.payments,
        )..where((p) => p.subscriptionId.equals(latest.id))).get();
        final valid = receipts.where((p) => p.voidedAt == null).toList();
        final receiptIds = valid.map((p) => p.id).toSet();
        final refunds = await (db.select(
          db.refunds,
        )..where((r) => r.subscriptionId.equals(latest.id))).get();
        paid =
            valid.fold<int>(0, (sum, p) => sum + p.amountMinor) -
            refunds
                .where((r) => receiptIds.contains(r.paymentId))
                .fold<int>(0, (sum, r) => sum + r.amountMinor);
        balance = await outstandingMinor(latest.id);
      }
      result.add(
        MemberSummary(
          member: member,
          latestSubscription: latest,
          currentSubscription: current,
          status: status,
          paidMinor: paid,
          outstandingMinor: balance,
          freezesUsed: memberFreezes
              .where((f) => f.status != 'cancelled')
              .length,
          photoPath: photoPaths[member.id],
        ),
      );
    }
    return result;
  }

  Future<MemberSummary?> getMemberSummaryById({
    required String memberId,
    required String actor,
    required DateTime businessDate,
    required DateTime nowUtc,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersDetails);
    final member =
        await (db.select(db.members)..where(
              (row) => row.id.equals(memberId) & row.branchId.equals(branchId),
            ))
            .getSingleOrNull();
    if (member == null) return null;
    final history =
        await (db.select(db.subscriptions)
              ..where(
                (row) =>
                    row.memberId.equals(memberId) &
                    row.branchId.equals(branchId),
              )
              ..orderBy([(row) => OrderingTerm.desc(row.createdAt)]))
            .get();
    final day = dateOnly(businessDate);
    final operational = history.where((subscription) {
      if (subscription.status == 'cancelled' &&
          (subscription.cancelledEffectiveAt == null ||
              !nowUtc.toUtc().isBefore(subscription.cancelledEffectiveAt!))) {
        return false;
      }
      return !day.isBefore(subscription.startDate) &&
          !day.isAfter(subscription.endDateInclusive);
    }).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));
    final freezes =
        await (db.select(db.membershipFreezes)..where(
              (row) =>
                  row.memberId.equals(memberId) & row.branchId.equals(branchId),
            ))
            .get();
    final isFrozen = freezes.any(
      (freeze) =>
          freeze.status == 'active' &&
          !day.isBefore(freeze.startDate) &&
          !day.isAfter(freeze.endDate),
    );
    final latest = history.isEmpty ? null : history.first;
    final current = operational.isEmpty ? null : operational.first;
    final status = member.archivedAt != null
        ? 'archived'
        : isFrozen
        ? 'frozen'
        : current != null
        ? current.endDateInclusive.difference(day).inDays <= 7
              ? 'expiring'
              : 'active'
        : history.isEmpty
        ? 'unsubscribed'
        : history.any((row) => row.startDate.isAfter(day))
        ? 'future'
        : 'expired';
    var paidMinor = 0;
    var outstanding = 0;
    if (latest != null) {
      final payments = await (db.select(
        db.payments,
      )..where((row) => row.subscriptionId.equals(latest.id))).get();
      final validPayments = payments.where((row) => row.voidedAt == null);
      final validIds = validPayments.map((row) => row.id).toSet();
      final refunds = await (db.select(
        db.refunds,
      )..where((row) => row.subscriptionId.equals(latest.id))).get();
      paidMinor =
          validPayments.fold<int>(
            0,
            (sum, payment) => sum + payment.amountMinor,
          ) -
          refunds
              .where((refund) => validIds.contains(refund.paymentId))
              .fold<int>(0, (sum, refund) => sum + refund.amountMinor);
      outstanding = await outstandingMinor(latest.id);
    }
    return MemberSummary(
      member: member,
      latestSubscription: latest,
      currentSubscription: current,
      status: status,
      paidMinor: paidMinor,
      outstandingMinor: outstanding,
      freezesUsed: freezes.where((row) => row.status != 'cancelled').length,
      photoPath:
          (await (db.select(db.memberPhotos)
                    ..where((photo) => photo.memberId.equals(memberId)))
                  .getSingleOrNull())
              ?.path,
    );
  }

  /// Search subscriptions visible in this repository's active branch. Opening
  /// a result also requires the existing member-details permission because the
  /// supported details UI is the member's subscription-history tab.
  Future<List<AssistantSubscriptionMatch>> searchSubscriptionsForAssistant({
    required String query,
    required String actor,
    int limit = 10,
  }) async {
    final term = query.trim();
    if (term.length < 2) return const [];
    await _requirePermission(actor, AppPermissionCatalog.subscriptionsView);
    await _requirePermission(actor, AppPermissionCatalog.membersDetails);
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actor, branchId: branchId);
    if (actorId != null && actorId != actor) {
      throw StateError('Unauthorized subscription search actor.');
    }

    final statement =
        db.select(db.subscriptions).join([
          innerJoin(
            db.members,
            db.members.id.equalsExp(db.subscriptions.memberId),
          ),
        ])..where(
          db.subscriptions.branchId.equals(branchId) &
              db.members.branchId.equals(branchId) &
              (db.subscriptions.id.contains(term) |
                  db.subscriptions.planNameSnapshot.contains(term) |
                  db.subscriptions.membershipTypeNameSnapshot.contains(term) |
                  db.members.name.contains(term) |
                  db.members.memberCode.contains(term) |
                  db.members.phone.contains(term)),
        );
    statement
      ..orderBy([
        OrderingTerm.desc(db.subscriptions.createdAt),
        OrderingTerm.asc(db.subscriptions.id),
      ])
      ..limit(limit.clamp(1, 20));
    final rows = await statement.get();
    return [
      for (final row in rows)
        AssistantSubscriptionMatch(
          subscription: row.readTable(db.subscriptions),
          member: row.readTable(db.members),
        ),
    ];
  }

  /// Revalidates an assistant-selected subscription before opening its parent
  /// member. The subscription and member must still belong to this branch.
  Future<String?> memberIdForAssistantSubscription({
    required String subscriptionId,
    required String expectedMemberId,
    required String actor,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.subscriptionsView);
    await _requirePermission(actor, AppPermissionCatalog.membersDetails);
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actor, branchId: branchId);
    if (actorId != null && actorId != actor) {
      throw StateError('Unauthorized subscription lookup actor.');
    }
    final row =
        await (db.select(db.subscriptions).join([
              innerJoin(
                db.members,
                db.members.id.equalsExp(db.subscriptions.memberId),
              ),
            ])..where(
              db.subscriptions.id.equals(subscriptionId) &
                  db.subscriptions.branchId.equals(branchId) &
                  db.members.id.equals(expectedMemberId) &
                  db.members.branchId.equals(branchId),
            ))
            .getSingleOrNull();
    return row?.readTable(db.members).id;
  }

  Future<MemberDetails> getMemberDetails({
    required String memberId,
    required String actor,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersDetails);
    final member = await _member(memberId);
    final subscriptions =
        await (db.select(db.subscriptions)
              ..where(
                (s) =>
                    s.memberId.equals(memberId) & s.branchId.equals(branchId),
              )
              ..orderBy([(s) => OrderingTerm.desc(s.createdAt)]))
            .get();
    final payments = <Payment>[];
    final refunds = <Refund>[];
    final adjustments = <FinancialAdjustment>[];
    for (final subscription in subscriptions) {
      payments.addAll(
        await (db.select(db.payments)
              ..where((p) => p.subscriptionId.equals(subscription.id))
              ..orderBy([(p) => OrderingTerm.desc(p.paidAt)]))
            .get(),
      );
      refunds.addAll(
        await (db.select(db.refunds)
              ..where((r) => r.subscriptionId.equals(subscription.id))
              ..orderBy([(r) => OrderingTerm.desc(r.refundedAt)]))
            .get(),
      );
      adjustments.addAll(
        await (db.select(db.financialAdjustments)
              ..where((a) => a.subscriptionId.equals(subscription.id))
              ..orderBy([(a) => OrderingTerm.desc(a.createdAt)]))
            .get(),
      );
    }
    final photo = await (db.select(
      db.memberPhotos,
    )..where((item) => item.memberId.equals(memberId))).getSingleOrNull();
    return MemberDetails(
      member: member,
      subscriptions: subscriptions,
      payments: payments,
      refunds: refunds,
      adjustments: adjustments,
      freezes:
          await (db.select(db.membershipFreezes)
                ..where((f) => f.memberId.equals(memberId))
                ..orderBy([(f) => OrderingTerm.desc(f.createdAt)]))
              .get(),
      attendance:
          await (db.select(db.attendanceVisits)
                ..where((v) => v.memberId.equals(memberId))
                ..orderBy([(v) => OrderingTerm.desc(v.checkInAt)]))
              .get(),
      photoPath: photo?.path,
    );
  }

  /// Finds active members by name, phone, membership code, or the opaque QR
  /// payload printed by this app (`TOPGYM:<token>`). This intentionally does
  /// not authorize attendance; [checkIn] rechecks account and membership state.
  Future<List<Member>> findAttendanceMembers(String query) async {
    await _requireContextAccess();
    await _requireViewIfAuthenticated(AppPermissionCatalog.attendanceView);
    final normalized = _normalizeLookup(query);
    if (normalized.isEmpty) return const [];
    // A scanner payload must be an exact identity, never a phone/name fragment.
    // Otherwise digits in an unknown QR could match an unrelated phone number.
    final prefixedQr =
        normalized.startsWith('topgym:') || normalized.startsWith('logicfit:');
    final qrValue = normalized.startsWith('topgym:')
        ? normalized.substring('topgym:'.length)
        : normalized.startsWith('logicfit:')
        ? normalized.substring('logicfit:'.length)
        : normalized;
    if (prefixedQr) {
      if (qrValue.isEmpty) return const [];
      return db
          .customSelect(
            'SELECT * FROM members WHERE archived_at IS NULL AND branch_id = ? '
            'AND (lower(qr_token) = ? OR lower(id) = ?) LIMIT 1',
            variables: [
              Variable.withString(branchId),
              Variable.withString(qrValue),
              Variable.withString(qrValue),
            ],
            readsFrom: {db.members},
          )
          .map((row) => db.members.map(row.data))
          .get();
    }
    final queryDigits = normalized.replaceAll(RegExp(r'[^0-9]'), '');
    final likeQuery = normalized.replaceAll('%', '').replaceAll('_', '');
    final phoneLike = queryDigits.isEmpty ? '' : '%$queryDigits%';
    return db
        .customSelect(
          r'''
          SELECT * FROM members
          WHERE archived_at IS NULL AND branch_id = ? AND (
            replace(lower(name), ' ', '') LIKE ? OR
            replace(lower(member_code), ' ', '') LIKE ? OR
            (? <> '' AND phone LIKE ?) OR
            (? <> '' AND lower(qr_token) = ?) OR
            lower(id) = ?
          )
          ORDER BY name COLLATE NOCASE
          LIMIT 25
          ''',
          variables: [
            Variable.withString(branchId),
            Variable.withString('%$likeQuery%'),
            Variable.withString('%$likeQuery%'),
            Variable.withString(phoneLike),
            Variable.withString(phoneLike),
            Variable.withString(qrValue),
            Variable.withString(qrValue),
            Variable.withString(normalized),
          ],
          readsFrom: {db.members},
        )
        .map((row) => db.members.map(row.data))
        .get();
  }

  /// Returns the one daily visit, if any. A closed visit remains authoritative
  /// for the day so rescanning cannot create a second attendance record.
  Future<AttendanceVisit?> findAttendanceVisitForDay({
    required String memberId,
    required DateTime businessDate,
  }) async {
    await _requireContextAccess();
    await _requireViewIfAuthenticated(AppPermissionCatalog.attendanceView);
    return (db.select(db.attendanceVisits)..where(
          (visit) =>
              visit.memberId.equals(memberId) &
              visit.branchId.equals(branchId) &
              visit.businessDate.equals(_dateKey(dateOnly(businessDate))),
        ))
        .getSingleOrNull();
  }

  String _normalizeLookup(String value) {
    final output = StringBuffer();
    for (final rune in value.toLowerCase().runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        output.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06f0 && rune <= 0x06f9) {
        output.writeCharCode(0x30 + rune - 0x06f0);
      } else if (rune >= 0x06f0 && rune <= 0x06f9) {
        output.writeCharCode(0x30 + rune - 0x06f0);
      } else if (rune == 0x0622 || rune == 0x0623 || rune == 0x0625) {
        output.writeCharCode(0x0627);
      } else if (rune == 0x0649) {
        output.writeCharCode(0x064a);
      } else if (rune > 0x20) {
        output.writeCharCode(rune);
      }
    }
    return output.toString();
  }

  Future<void> _record({
    required String actor,
    required String action,
    required String entityType,
    required String entityId,
    String? operationBranchId,
    Map<String, Object?>? prior,
    required Map<String, Object?> next,
  }) async {
    final at = DateTime.now().toUtc();
    final recordBranchId = operationBranchId ?? branchId;
    final payload = <String, Object?>{
      'version': 1,
      'operation_id': _id(),
      'actor_id': actor,
      'action': action,
      'entity_type': entityType,
      'entity_id': entityId,
      'branch_id': recordBranchId,
      'occurred_at': at.toIso8601String(),
      'prior': prior,
      'next': next,
    };
    final json = jsonEncode(payload);
    final sequence = await allocateOutboxSequence(db);
    await db
        .into(db.auditLogs)
        .insert(
          AuditLogsCompanion.insert(
            id: _id(),
            branchId: Value(recordBranchId),
            actorId: actor,
            action: action,
            entityType: entityType,
            entityId: entityId,
            priorStateJson: Value(prior == null ? null : jsonEncode(prior)),
            nextStateJson: jsonEncode(next),
            at: at,
          ),
        );
    await db
        .into(db.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            operationId: payload['operation_id']! as String,
            entityId: entityId,
            operationType: '$entityType.$action',
            branchId: Value(recordBranchId),
            payloadJson: json,
            payloadHash: sha256.convert(utf8.encode(json)).toString(),
            sequence: sequence,
            createdAt: at,
          ),
        );
  }

  Future<String> createMember({
    required String actor,
    required String memberCode,
    required String name,
    required String phone,
    String? notes,
    String? sectionId,
    DateTime? createdAt,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersCreate);
    if (name.trim().isEmpty ||
        memberCode.trim().isEmpty ||
        actor.trim().isEmpty) {
      throw ArgumentError('Member code, name, phone, and actor are required.');
    }
    PhoneValidationService.requireValid(phone);
    if (sectionId != null) {
      final section =
          await (db.select(db.branchSections)..where(
                (row) =>
                    row.id.equals(sectionId) &
                    row.branchId.equals(branchId) &
                    row.isEnabled.equals(true),
              ))
              .getSingleOrNull();
      if (section == null) {
        throw StateError('Selected member section is unavailable.');
      }
    }
    final id = _id();
    final created = _instant(createdAt ?? DateTime.now());
    await db.transaction(() async {
      await _assertUniqueMemberPhone(phone);
      await db
          .into(db.members)
          .insert(
            MembersCompanion.insert(
              id: id,
              branchId: Value(branchId),
              sectionId: Value(sectionId),
              memberCode: memberCode.trim(),
              qrToken: Value(_id().replaceAll('-', '')),
              name: name.trim(),
              phone: phone.trim(),
              notes: Value(notes?.trim()),
              createdAt: created,
            ),
          );
      await _record(
        actor: actor,
        action: 'create',
        entityType: 'member',
        entityId: id,
        next: {
          'member_code': memberCode.trim(),
          'name': name.trim(),
          'phone': phone.trim(),
          'notes': notes?.trim(),
          'branch_id': branchId,
          'section_id': sectionId,
          'created_at': created.toIso8601String(),
        },
      );
    });
    return id;
  }

  Future<String> nextMemberCode() async {
    final rows = await db
        .customSelect(
          "SELECT member_code FROM members WHERE member_code GLOB 'TG-[0-9]*'",
        )
        .get();
    var highest = 0;
    for (final row in rows) {
      final match = RegExp(
        r'^TG-(\d+)$',
      ).firstMatch(row.read<String>('member_code'));
      if (match != null) {
        highest = highest > int.parse(match.group(1)!)
            ? highest
            : int.parse(match.group(1)!);
      }
    }
    return 'TG-${(highest + 1).toString().padLeft(6, '0')}';
  }

  Future<({String memberId, String subscriptionId, String memberCode})>
  registerMember({
    required String actor,
    required String name,
    required String phone,
    String? notes,
    String? sectionId,
    required DateTime registrationDate,
    required String planCode,
    required String membershipTypeCode,
    required DateTime startDate,
    required DateTime now,
    String? photoPath,
    int? photoSizeBytes,
    DiscountType? discountType,
    int discountValue = 0,
    bool authorizedDiscount = false,
    int initialPaymentMinor = 0,
    PaymentMethod? paymentMethod,
    DateTime? collectedAt,
  }) async {
    // A member plus priced subscription is a sale even when the first payment
    // is deferred. Keep the bundled registration operation behind the same
    // authorization boundary as any other subscription mutation.
    await _requirePermission(actor, AppPermissionCatalog.membersCreate);
    await _requirePermission(actor, AppPermissionCatalog.subscriptionCreate);
    if (initialPaymentMinor > 0) {
      await _requirePermission(actor, AppPermissionCatalog.membersPayment);
    }
    if (discountValue > 0) {
      await _requirePermission(actor, AppPermissionCatalog.membersDiscount);
    }
    if (name.trim().isEmpty) {
      throw ArgumentError('Member name is required.');
    }
    PhoneValidationService.requireValid(phone);
    return db.transaction(() async {
      final memberCode = await nextMemberCode();
      final duplicate = await (db.select(
        db.members,
      )..where((m) => m.memberCode.equals(memberCode))).getSingleOrNull();
      if (duplicate != null) {
        throw StateError(
          'Membership code $memberCode is already in use. Retry registration.',
        );
      }
      final memberId = await createMember(
        actor: actor,
        memberCode: memberCode,
        name: name,
        phone: phone,
        notes: notes,
        sectionId: sectionId,
        createdAt: registrationDate,
      );
      if (photoPath != null) {
        _validatePhotoMetadata(photoPath, photoSizeBytes);
        await db
            .into(db.memberPhotos)
            .insert(
              MemberPhotosCompanion.insert(
                memberId: memberId,
                path: photoPath,
                sizeBytes: photoSizeBytes!,
                updatedAt: DateTime.now().toUtc(),
              ),
            );
      } else if (photoSizeBytes != null) {
        throw ArgumentError('Photo size cannot be saved without a photo.');
      }
      final subscriptionId = await createSubscription(
        memberId: memberId,
        planCode: planCode,
        membershipTypeCode: membershipTypeCode,
        actor: actor,
        startDate: startDate,
        now: now,
        discountType: discountType,
        discountValue: discountValue,
        authorizedDiscount: authorizedDiscount,
        advancePaymentMinor: initialPaymentMinor,
        paymentMethod: initialPaymentMinor > 0 ? paymentMethod : null,
        collectedAt: initialPaymentMinor > 0 ? collectedAt : null,
      );
      return (
        memberId: memberId,
        subscriptionId: subscriptionId,
        memberCode: memberCode,
      );
    });
  }

  /// Reads device-local image metadata only. This path is never added to sync
  /// payloads, and the active branch and normal member-view permission apply.
  Future<String?> memberPhotoPath({
    required String memberId,
    String? actor,
  }) async {
    await _requireContextAccess();
    if (actor != null) {
      await _requirePermission(actor, AppPermissionCatalog.membersView);
    } else {
      await _requireViewIfAuthenticated(AppPermissionCatalog.membersView);
    }
    final member =
        await (db.select(db.members)..where(
              (row) => row.id.equals(memberId) & row.branchId.equals(branchId),
            ))
            .getSingleOrNull();
    if (member == null) return null;
    return (await (db.select(
          db.memberPhotos,
        )..where((photo) => photo.memberId.equals(memberId))).getSingleOrNull())
        ?.path;
  }

  /// Updates only local photo metadata. The local audit is atomic with the
  /// change; the absolute filesystem path is deliberately excluded from the
  /// cloud outbox and all member, finance and subscription records are intact.
  Future<void> setMemberPhoto({
    required String memberId,
    required String actor,
    required String? photoPath,
    int? photoSizeBytes,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersEdit);
    if (photoPath != null) _validatePhotoMetadata(photoPath, photoSizeBytes);
    if (photoPath == null && photoSizeBytes != null) {
      throw ArgumentError('Photo size cannot be saved without a photo.');
    }
    await db.transaction(() async {
      final member =
          await (db.select(db.members)..where(
                (row) =>
                    row.id.equals(memberId) & row.branchId.equals(branchId),
              ))
              .getSingleOrNull();
      if (member == null) {
        throw StateError('Member is not available in this branch.');
      }
      if (member.archivedAt != null) {
        throw StateError('Archived members must be restored before editing.');
      }
      final prior = await (db.select(
        db.memberPhotos,
      )..where((photo) => photo.memberId.equals(memberId))).getSingleOrNull();
      if (prior?.path == photoPath &&
          (photoPath == null || prior?.sizeBytes == photoSizeBytes)) {
        return;
      }
      if (photoPath == null) {
        await (db.delete(
          db.memberPhotos,
        )..where((photo) => photo.memberId.equals(memberId))).go();
      } else {
        await db
            .into(db.memberPhotos)
            .insertOnConflictUpdate(
              MemberPhotosCompanion.insert(
                memberId: memberId,
                path: photoPath,
                sizeBytes: photoSizeBytes!,
                updatedAt: DateTime.now().toUtc(),
              ),
            );
      }
      await db
          .into(db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: _id(),
              branchId: Value(branchId),
              actorId: actor,
              action: 'member.photo.update',
              entityType: 'member_photo',
              entityId: memberId,
              priorStateJson: Value(
                jsonEncode({'photo_present': prior != null}),
              ),
              nextStateJson: jsonEncode({'photo_present': photoPath != null}),
              at: DateTime.now().toUtc(),
            ),
          );
    });
  }

  void _validatePhotoMetadata(String path, int? sizeBytes) {
    if (path.trim().isEmpty ||
        sizeBytes == null ||
        sizeBytes <= 0 ||
        sizeBytes > 2097152) {
      throw ArgumentError(
        'Member photo must be a compressed local image up to 2 MB.',
      );
    }
  }

  Future<void> updateMember({
    required String memberId,
    required String actor,
    required String name,
    required String phone,
    String? notes,
    String? memberCode,
    DateTime? registrationDate,
    String? correctionReason,
    bool photoChanged = false,
    String? photoPath,
    int? photoSizeBytes,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersEdit);
    if (name.trim().isEmpty) {
      throw ArgumentError('Member name is required.');
    }
    if (photoChanged && photoPath != null) {
      _validatePhotoMetadata(photoPath, photoSizeBytes);
    }
    if (photoChanged && photoPath == null && photoSizeBytes != null) {
      throw ArgumentError('Photo size cannot be saved without a photo.');
    }
    await db.transaction(() async {
      final member = await _member(memberId);
      if (member.archivedAt != null) {
        throw StateError('Archived members must be restored before editing.');
      }
      final code = memberCode?.trim() ?? member.memberCode;
      final registration = registrationDate == null
          ? member.createdAt
          : _instant(registrationDate);
      final identityChanged =
          code != member.memberCode ||
          !registration.isAtSameMomentAs(member.createdAt);
      if (identityChanged) {
        if (correctionReason == null || correctionReason.trim().isEmpty) {
          throw ArgumentError('سبب تصحيح الكود أو تاريخ التسجيل مطلوب.');
        }
        if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,39}$').hasMatch(code)) {
          throw ArgumentError(
            'الكود: من 1 إلى 40 حرفًا إنجليزيًا أو رقمًا أو شرطة.',
          );
        }
        if (registration.isAfter(DateTime.now().toUtc()) ||
            registration.year < 2000) {
          throw ArgumentError('تاريخ التسجيل يجب أن يكون بين عام 2000 واليوم.');
        }
        final duplicate =
            await (db.select(db.members)..where(
                  (m) =>
                      m.memberCode.lower().equals(code.toLowerCase()) &
                      m.id.equals(memberId).not(),
                ))
                .getSingleOrNull();
        if (duplicate != null) throw StateError('كود العضوية مستخدم بالفعل.');
      }
      // Preserve legacy numbers when the employee edits a different field.
      if (phone.trim().isEmpty || phone.trim() != member.phone.trim()) {
        PhoneValidationService.requireValid(phone);
      }
      if (PhoneValidationService.normalizeForComparison(phone) !=
          PhoneValidationService.normalizeForComparison(member.phone)) {
        await _assertUniqueMemberPhone(phone, excludingMemberId: memberId);
      }
      final next = {
        'name': name.trim(),
        'phone': phone.trim(),
        'notes': notes?.trim(),
        if (identityChanged) ...{
          'member_code': code,
          'created_at': registration.toIso8601String(),
          'reason': correctionReason!.trim(),
        },
      };
      final profileChanged =
          name.trim() != member.name ||
          phone.trim() != member.phone ||
          notes?.trim() != member.notes ||
          identityChanged;
      if (profileChanged) {
        await (db.update(
          db.members,
        )..where((row) => row.id.equals(memberId))).write(
          MembersCompanion(
            name: Value(name.trim()),
            phone: Value(phone.trim()),
            notes: Value(notes?.trim()),
            memberCode: Value(code),
            createdAt: Value(registration),
            rowVersion: Value(member.rowVersion + 1),
          ),
        );
        await _record(
          actor: actor,
          action: 'update',
          entityType: 'member',
          entityId: memberId,
          prior: {
            'name': member.name,
            'phone': member.phone,
            'notes': member.notes,
            if (identityChanged) ...{
              'member_code': member.memberCode,
              'created_at': member.createdAt.toIso8601String(),
            },
          },
          next: next,
        );
      }
      if (photoChanged) {
        final prior = await (db.select(
          db.memberPhotos,
        )..where((photo) => photo.memberId.equals(memberId))).getSingleOrNull();
        if (prior?.path != photoPath ||
            (photoPath != null && prior?.sizeBytes != photoSizeBytes)) {
          if (photoPath == null) {
            await (db.delete(
              db.memberPhotos,
            )..where((photo) => photo.memberId.equals(memberId))).go();
          } else {
            await db
                .into(db.memberPhotos)
                .insertOnConflictUpdate(
                  MemberPhotosCompanion.insert(
                    memberId: memberId,
                    path: photoPath,
                    sizeBytes: photoSizeBytes!,
                    updatedAt: DateTime.now().toUtc(),
                  ),
                );
          }
          await db
              .into(db.auditLogs)
              .insert(
                AuditLogsCompanion.insert(
                  id: _id(),
                  branchId: Value(branchId),
                  actorId: actor,
                  action: 'member.photo.update',
                  entityType: 'member_photo',
                  entityId: memberId,
                  priorStateJson: Value(
                    jsonEncode({'photo_present': prior != null}),
                  ),
                  nextStateJson: jsonEncode({
                    'photo_present': photoPath != null,
                  }),
                  at: DateTime.now().toUtc(),
                ),
              );
        }
      }
    });
  }

  /// Explicit correction of a purchased snapshot. Never rewrites its receipts,
  /// refunds, visits or freezes. A version check prevents stale form saves.
  Future<void> correctSubscription({
    required String subscriptionId,
    required String actor,
    required int expectedVersion,
    required String planId,
    required String membershipTypeId,
    required DateTime startDate,
    required int originalPriceMinor,
    DiscountType? discountType,
    int discountValue = 0,
    required String reason,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.subscriptionCorrect);
    if (reason.trim().isEmpty) throw ArgumentError('سبب تصحيح الاشتراك مطلوب.');
    await db.transaction(() async {
      final old = await _subscription(subscriptionId);
      final member = await _member(old.memberId);
      if (member.archivedAt != null || old.status == 'cancelled') {
        throw StateError('استعد العضو والاشتراك قبل التصحيح.');
      }
      if (old.rowVersion != expectedVersion) {
        throw StateError('تغير الاشتراك؛ أغلق النافذة وأعد فتحها.');
      }
      final plan = await _package(planId);
      final type = await _membershipType(membershipTypeId);
      final changedPlan = planId != old.planId;
      final changedType = membershipTypeId != old.membershipTypeId;
      if ((changedPlan && (!plan.isActive || plan.archivedAt != null)) ||
          (changedType && (!type.isActive || type.archivedAt != null))) {
        throw StateError('اختر باقة ونوع عضوية نشطين.');
      }
      final price =
          await (db.select(db.planPrices)..where(
                (p) =>
                    p.planId.equals(planId) &
                    p.membershipTypeId.equals(membershipTypeId) &
                    p.isActive.equals(true) &
                    p.archivedAt.isNull(),
              ))
              .getSingleOrNull();
      if ((changedPlan || changedType) && price == null) {
        throw StateError('لا يوجد سعر نشط للباقة والمدة المختارتين.');
      }
      final unit = changedType ? type.durationUnit : old.durationUnitSnapshot;
      final duration = changedType
          ? type.durationValue
          : old.durationValueSnapshot;
      final start = dateOnly(startDate);
      final end = membershipEndDateInclusive(start, unit, duration);
      final total = discountedPrice(
        listPriceMinor: originalPriceMinor,
        type: discountType,
        discountValue: discountValue,
      );
      final other =
          await (db.select(db.subscriptions)..where(
                (s) =>
                    s.memberId.equals(old.memberId) &
                    s.id.equals(subscriptionId).not(),
              ))
              .get();
      if (other.any(
        (s) =>
            (s.status != 'cancelled' ||
                (s.cancelledEffectiveAt != null &&
                    s.cancelledEffectiveAt!.isAfter(start))) &&
            rangesOverlap(start, end, s.startDate, s.endDateInclusive),
      )) {
        throw StateError('الفترة تتداخل مع اشتراك أو تجديد محفوظ.');
      }
      final freezes =
          await (db.select(db.membershipFreezes)..where(
                (f) =>
                    f.subscriptionId.equals(subscriptionId) &
                    f.status.equals('cancelled').not(),
              ))
              .get();
      if (freezes.any(
        (f) => f.startDate.isBefore(start) || f.endDate.isAfter(end),
      )) {
        throw StateError(
          'الفترة الجديدة لا تشمل سجل التجميد؛ لا يمكن تغييرها.',
        );
      }
      final visits = await (db.select(
        db.attendanceVisits,
      )..where((v) => v.subscriptionId.equals(subscriptionId))).get();
      if (visits.any(
        (v) => v.businessDate.isBefore(start) || v.businessDate.isAfter(end),
      )) {
        throw StateError(
          'الفترة الجديدة لا تشمل زيارات مسجلة؛ لا يمكن تغييرها.',
        );
      }
      // Use the un-clamped ledger equation to reject an implicit credit.
      final receipts =
          await (db.select(db.payments)..where(
                (p) =>
                    p.subscriptionId.equals(subscriptionId) &
                    p.voidedAt.isNull(),
              ))
              .get();
      final receiptIds = receipts.map((p) => p.id).toSet();
      final refunds = await (db.select(
        db.refunds,
      )..where((r) => r.subscriptionId.equals(subscriptionId))).get();
      final adjustments = await (db.select(
        db.financialAdjustments,
      )..where((a) => a.subscriptionId.equals(subscriptionId))).get();
      final paid = receipts.fold(0, (sum, p) => sum + p.amountMinor);
      final returned = refunds
          .where((r) => receiptIds.contains(r.paymentId))
          .fold(0, (sum, r) => sum + r.amountMinor);
      final adjustment = adjustments.fold(
        0,
        (sum, a) => sum + (a.type == 'charge' ? a.amountMinor : -a.amountMinor),
      );
      if (total + adjustment - paid + returned < 0) {
        throw StateError(
          'السعر الجديد أقل من صافي المسدد؛ سجّل ردًا موثقًا أولًا.',
        );
      }
      final status =
          start.isAfter(_businessClock.cairoDate(DateTime.now().toUtc()))
          ? 'queued'
          : 'active';
      final next = old.copyWith(
        planId: planId,
        planNameSnapshot: changedPlan ? plan.nameAr : old.planNameSnapshot,
        planCodeSnapshot: changedPlan ? plan.code : old.planCodeSnapshot,
        planPriceId: Value(
          changedPlan || changedType ? price!.id : old.planPriceId,
        ),
        membershipTypeId: Value(membershipTypeId),
        membershipTypeNameSnapshot: changedType
            ? type.nameAr
            : old.membershipTypeNameSnapshot,
        membershipTypeCodeSnapshot: changedType
            ? type.code
            : old.membershipTypeCodeSnapshot,
        durationUnitSnapshot: unit,
        durationValueSnapshot: duration,
        startDate: start,
        endDateInclusive: end,
        originalPriceMinor: originalPriceMinor,
        discountType: Value(discountType?.name),
        discountValue: discountValue,
        finalPriceMinor: total,
        status: status,
        rowVersion: old.rowVersion + 1,
      );
      await (db.update(db.subscriptions)
            ..where((s) => s.id.equals(subscriptionId)))
          .write(next.toCompanion(false));
      await _record(
        actor: actor,
        action: 'correct',
        entityType: 'subscription',
        entityId: subscriptionId,
        prior: old.toJson(),
        next: {...next.toJson(), 'reason': reason.trim()},
      );
    });
  }

  Future<void> _assertUniqueMemberPhone(
    String phone, {
    String? excludingMemberId,
  }) async {
    final normalized = PhoneValidationService.normalizeForComparison(phone);
    if (normalized.isEmpty) {
      throw ArgumentError('Member phone must contain at least one digit.');
    }
    final existing = await db
        .customSelect('SELECT id, phone FROM members')
        .get();
    for (final row in existing) {
      final id = row.read<String>('id');
      if (id == excludingMemberId) continue;
      if (PhoneValidationService.normalizeForComparison(
            row.read<String>('phone'),
          ) ==
          normalized) {
        throw const DuplicateMemberPhoneException();
      }
    }
  }

  Future<void> archiveMember({
    required String memberId,
    required String actor,
    required DateTime at,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersArchive);
    await db.transaction(() async {
      final member = await _member(memberId);
      if (member.archivedAt != null) return;
      final archived = _instant(at);
      await (db.update(
        db.members,
      )..where((row) => row.id.equals(memberId))).write(
        MembersCompanion(
          archivedAt: Value(archived),
          rowVersion: Value(member.rowVersion + 1),
        ),
      );
      await _record(
        actor: actor,
        action: 'archive',
        entityType: 'member',
        entityId: memberId,
        prior: {'archived_at': null},
        next: {'archived_at': archived.toIso8601String()},
      );
    });
  }

  Future<void> restoreMember({
    required String memberId,
    required String actor,
    required DateTime at,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersRestore);
    await db.transaction(() async {
      final member = await _member(memberId);
      if (member.archivedAt == null) {
        throw StateError('Member is not archived.');
      }
      await (db.update(
        db.members,
      )..where((row) => row.id.equals(memberId))).write(
        MembersCompanion(
          archivedAt: const Value(null),
          rowVersion: Value(member.rowVersion + 1),
        ),
      );
      await _record(
        actor: actor,
        action: 'restore',
        entityType: 'member',
        entityId: memberId,
        prior: {'archived_at': member.archivedAt!.toIso8601String()},
        next: {
          'archived_at': null,
          'restored_at': _instant(at).toIso8601String(),
        },
      );
    });
  }

  Future<String> createSubscription({
    required String memberId,
    required String planCode,
    required String membershipTypeCode,
    required String actor,
    required DateTime startDate,
    required DateTime now,
    DiscountType? discountType,
    int discountValue = 0,
    bool authorizedDiscount = false,
    int advancePaymentMinor = 0,
    PaymentMethod? paymentMethod,
    DateTime? collectedAt,
  }) async {
    // Creating a subscription books a priced service and changes the
    // member's financial balance; a zero-payment subscription is still a
    // financial operation.
    await _requirePermission(actor, AppPermissionCatalog.subscriptionCreate);
    if (advancePaymentMinor > 0) {
      await _requirePermission(actor, AppPermissionCatalog.membersPayment);
    }
    if (discountValue > 0) {
      await _requirePermission(actor, AppPermissionCatalog.membersDiscount);
    }
    if (discountValue > 0 && !authorizedDiscount) {
      throw StateError('Discount requires authorization.');
    }
    if (advancePaymentMinor < 0) {
      throw ArgumentError('Payment cannot be negative.');
    }
    if (advancePaymentMinor > 0 && paymentMethod == null) {
      throw ArgumentError('Payment method is required.');
    }
    final id = _id();
    await db.transaction(() async {
      final member = await _member(memberId);
      if (member.archivedAt != null) {
        throw StateError('Archived members cannot receive subscriptions.');
      }
      final plan =
          await (db.select(db.membershipPlans)..where(
                (p) =>
                    p.code.equals(planCode) &
                    p.isActive.equals(true) &
                    p.archivedAt.isNull(),
              ))
              .getSingleOrNull();
      if (plan == null) throw StateError('Package is unavailable.');
      final type =
          await (db.select(db.membershipTypes)..where(
                (t) =>
                    t.code.equals(membershipTypeCode) &
                    t.isActive.equals(true) &
                    t.archivedAt.isNull(),
              ))
              .getSingleOrNull();
      if (type == null) throw StateError('Membership duration is unavailable.');
      final priceRow =
          await (db.select(db.planPrices)..where(
                (p) =>
                    p.planId.equals(plan.id) &
                    p.membershipTypeId.equals(type.id) &
                    p.isActive.equals(true) &
                    p.archivedAt.isNull(),
              ))
              .getSingleOrNull();
      if (priceRow == null) {
        throw StateError(
          'An active price is not configured for this package and duration.',
        );
      }
      final start = dateOnly(startDate);
      final existing = await (db.select(
        db.subscriptions,
      )..where((s) => s.memberId.equals(memberId))).get();
      final previous = existing.where((s) => s.status != 'cancelled').toList()
        ..sort((a, b) => a.endDateInclusive.compareTo(b.endDateInclusive));
      final previousId = previous.isEmpty ? null : previous.last.id;
      final price = discountedPrice(
        listPriceMinor: priceRow.priceMinor,
        type: discountType,
        discountValue: discountValue,
      );
      if (advancePaymentMinor > price) {
        throw ArgumentError('Advance payment exceeds subscription price.');
      }
      final end = membershipEndDateInclusive(
        start,
        type.durationUnit,
        type.durationValue,
      );
      if (existing.any(
        (s) =>
            (s.status != 'cancelled' ||
                (s.cancelledEffectiveAt != null &&
                    s.cancelledEffectiveAt!.isAfter(start))) &&
            rangesOverlap(start, end, s.startDate, s.endDateInclusive),
      )) {
        throw StateError(
          'Subscription dates overlap an existing booked membership.',
        );
      }
      await db
          .into(db.subscriptions)
          .insert(
            SubscriptionsCompanion.insert(
              id: id,
              memberId: memberId,
              planId: plan.id,
              previousSubscriptionId: Value(previousId),
              planNameSnapshot: plan.nameAr,
              planCodeSnapshot: plan.code,
              planPriceId: Value(priceRow.id),
              membershipTypeId: Value(type.id),
              membershipTypeNameSnapshot: Value(type.nameAr),
              membershipTypeCodeSnapshot: Value(type.code),
              durationUnitSnapshot: Value(type.durationUnit),
              durationValueSnapshot: Value(type.durationValue),
              startDate: start,
              endDateInclusive: end,
              originalPriceMinor: priceRow.priceMinor,
              discountType: Value(discountType?.name),
              discountValue: Value(discountValue),
              finalPriceMinor: price,
              status: Value(
                start.isAfter(_businessClock.cairoDate(now))
                    ? 'queued'
                    : 'active',
              ),
              createdAt: _instant(now),
            ),
          );
      await _record(
        actor: actor,
        action: 'create',
        entityType: 'subscription',
        entityId: id,
        next: {
          'member_id': memberId,
          'plan_id': plan.id,
          'plan_name': plan.nameAr,
          'plan_code': plan.code,
          'plan_price_id': priceRow.id,
          'membership_type_id': type.id,
          'membership_type_code': type.code,
          'membership_type_name': type.nameAr,
          'start_date': _dateKey(start),
          'end_date_inclusive': _dateKey(end),
          'duration_unit': type.durationUnit,
          'duration_value': type.durationValue,
          'previous_subscription_id': previousId,
          'status': start.isAfter(_businessClock.cairoDate(now))
              ? 'queued'
              : 'active',
          'created_at': _instant(now).toIso8601String(),
          'list_price_minor': priceRow.priceMinor,
          'discount_type': discountType?.name,
          'discount_value': discountValue,
          'final_price_minor': price,
          'advance_payment_minor': advancePaymentMinor,
        },
      );
      if (advancePaymentMinor > 0) {
        final paymentId = _id();
        final paidAt = collectedAt ?? now;
        await _insertPayment(
          subscriptionId: id,
          actor: actor,
          amountMinor: advancePaymentMinor,
          method: paymentMethod!,
          paidAt: paidAt,
          id: paymentId,
        );
        await _record(
          actor: actor,
          action: 'record',
          entityType: 'payment',
          entityId: paymentId,
          next: {
            'subscription_id': id,
            'amount_minor': advancePaymentMinor,
            'method': paymentMethod.name,
            'paid_at': _instant(paidAt).toIso8601String(),
          },
        );
      }
    });
    return id;
  }

  Future<String> renew({
    required String memberId,
    required String planCode,
    required String membershipTypeCode,
    required String actor,
    required DateTime renewalDate,
    required DateTime now,
    DateTime? authorizedStartDate,
    bool authorizedDateChange = false,
    int advancePaymentMinor = 0,
    PaymentMethod? paymentMethod,
    DateTime? collectedAt,
    DiscountType? discountType,
    int discountValue = 0,
    bool authorizedDiscount = false,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersRenew);
    if (advancePaymentMinor > 0) {
      await _requirePermission(actor, AppPermissionCatalog.membersPayment);
    }
    if (discountValue > 0) {
      await _requirePermission(actor, AppPermissionCatalog.membersDiscount);
    }
    final previous = await (db.select(
      db.subscriptions,
    )..where((s) => s.memberId.equals(memberId))).get();
    final defaultStart = earlyRenewalStart(
      previous
          .where((s) => s.status != 'cancelled')
          .map((s) => s.endDateInclusive),
      renewalDate,
    );
    if (authorizedStartDate != null && !authorizedDateChange) {
      throw StateError('Manual renewal date requires authorization.');
    }
    if (authorizedStartDate != null) {
      await _requirePermission(
        actor,
        AppPermissionCatalog.subscriptionChangeDates,
      );
    }
    return createSubscription(
      memberId: memberId,
      planCode: planCode,
      membershipTypeCode: membershipTypeCode,
      actor: actor,
      startDate: authorizedStartDate ?? defaultStart,
      now: now,
      advancePaymentMinor: advancePaymentMinor,
      paymentMethod: paymentMethod,
      collectedAt: collectedAt,
      discountType: discountType,
      discountValue: discountValue,
      authorizedDiscount: authorizedDiscount,
    );
  }

  Future<DateTime> suggestedRenewalStart({
    required String memberId,
    required DateTime renewalDate,
  }) async {
    final existing = await (db.select(
      db.subscriptions,
    )..where((s) => s.memberId.equals(memberId))).get();
    return earlyRenewalStart(
      existing
          .where((s) => s.status != 'cancelled')
          .map((s) => s.endDateInclusive),
      renewalDate,
    );
  }

  Future<String> recordPayment({
    required String subscriptionId,
    required String actor,
    required int amountMinor,
    required PaymentMethod method,
    required DateTime paidAt,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersPayment);
    if (amountMinor <= 0) {
      throw ArgumentError(
        'Payment must be positive; zero payments are not receipts.',
      );
    }
    final id = _id();
    await db.transaction(() async {
      final subscription = await _subscription(subscriptionId);
      final outstanding = await outstandingMinor(subscriptionId);
      if (amountMinor > outstanding) {
        throw StateError(
          'Payment exceeds the outstanding subscription balance.',
        );
      }
      await _insertPayment(
        subscriptionId: subscriptionId,
        actor: actor,
        amountMinor: amountMinor,
        method: method,
        paidAt: paidAt,
        id: id,
      );
      await _record(
        actor: actor,
        action: 'record',
        entityType: 'payment',
        entityId: id,
        next: {
          'subscription_id': subscriptionId,
          'amount_minor': amountMinor,
          'method': method.name,
          'paid_at': _instant(paidAt).toIso8601String(),
          'subscription_final_price_minor': subscription.finalPriceMinor,
        },
      );
    });
    return id;
  }

  Future<void> _insertPayment({
    required String subscriptionId,
    required String actor,
    required int amountMinor,
    required PaymentMethod method,
    required DateTime paidAt,
    String? id,
  }) async {
    if (amountMinor <= 0) throw ArgumentError('Payment must be positive.');
    await db
        .into(db.payments)
        .insert(
          PaymentsCompanion.insert(
            id: id ?? _id(),
            subscriptionId: Value(subscriptionId),
            amountMinor: amountMinor,
            method: method.name,
            paidAt: _instant(paidAt),
            recordedBy: actor,
          ),
        );
  }

  Future<String> refund({
    required String paymentId,
    required String actor,
    required int amountMinor,
    required PaymentMethod method,
    required String reason,
    required DateTime refundedAt,
    required bool authorized,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersRefund);
    if (!authorized) throw StateError('Refund requires authorization.');
    if (amountMinor <= 0 || reason.trim().isEmpty) {
      throw ArgumentError('A positive refund and reason are required.');
    }
    final id = _id();
    await db.transaction(() async {
      final payment = await (db.select(
        db.payments,
      )..where((p) => p.id.equals(paymentId))).getSingle();
      if (payment.branchId != branchId) {
        throw StateError('Payment is outside the active branch.');
      }
      if (payment.voidedAt != null) {
        throw StateError('Voided receipts cannot be refunded.');
      }
      final refunded =
          await (db.selectOnly(db.refunds)
                ..addColumns([db.refunds.amountMinor.sum()])
                ..where(db.refunds.paymentId.equals(paymentId)))
              .getSingle();
      final totalRefunded = refunded.read(db.refunds.amountMinor.sum()) ?? 0;
      if (totalRefunded + amountMinor > payment.amountMinor) {
        throw StateError('Refund exceeds eligible receipt balance.');
      }
      await db
          .into(db.refunds)
          .insert(
            RefundsCompanion.insert(
              id: id,
              paymentId: paymentId,
              subscriptionId: Value(payment.subscriptionId),
              amountMinor: amountMinor,
              method: method.name,
              refundedAt: _instant(refundedAt),
              reason: reason.trim(),
              recordedBy: actor,
            ),
          );
      await _record(
        actor: actor,
        action: 'refund',
        entityType: 'refund',
        entityId: id,
        next: {
          'payment_id': paymentId,
          'subscription_id': payment.subscriptionId,
          'amount_minor': amountMinor,
          'method': method.name,
          'refunded_at': _instant(refundedAt).toIso8601String(),
          'reason': reason.trim(),
        },
      );
    });
    return id;
  }

  Future<void> voidPayment({
    required String paymentId,
    required String actor,
    required String reason,
    required DateTime at,
    required bool authorized,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersRefund);
    if (!authorized) {
      throw StateError('Receipt reversal requires authorization.');
    }
    if (reason.trim().isEmpty) {
      throw ArgumentError('A reversal reason is required.');
    }
    await db.transaction(() async {
      final p = await (db.select(
        db.payments,
      )..where((row) => row.id.equals(paymentId))).getSingle();
      if (p.voidedAt != null) throw StateError('Receipt is already voided.');
      final hasRefund = await (db.select(
        db.refunds,
      )..where((r) => r.paymentId.equals(paymentId))).get();
      if (hasRefund.isNotEmpty) {
        throw StateError(
          'Refunded receipt cannot be voided; reverse the refund separately.',
        );
      }
      final voided = _instant(at);
      await (db.update(
        db.payments,
      )..where((row) => row.id.equals(paymentId))).write(
        PaymentsCompanion(
          voidedAt: Value(voided),
          voidReason: Value(reason.trim()),
        ),
      );
      await _record(
        actor: actor,
        action: 'void',
        entityType: 'payment',
        entityId: paymentId,
        prior: {'voided_at': null},
        next: {'voided_at': voided.toIso8601String(), 'reason': reason.trim()},
      );
    });
  }

  Future<String> replacePayment({
    required String paymentId,
    required String actor,
    required int replacementAmountMinor,
    required PaymentMethod replacementMethod,
    required String reason,
    required DateTime paidAt,
    required bool authorized,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersRefund);
    if (!authorized) {
      throw StateError('Receipt replacement requires authorization.');
    }
    if (replacementAmountMinor <= 0 || reason.trim().isEmpty) {
      throw ArgumentError(
        'A positive replacement receipt and reason are required.',
      );
    }
    final replacementId = _id();
    await db.transaction(() async {
      final original = await (db.select(
        db.payments,
      )..where((payment) => payment.id.equals(paymentId))).getSingle();
      if (original.branchId != branchId) {
        throw StateError('Payment is outside the active branch.');
      }
      if (original.subscriptionId == null) {
        throw StateError('Use the session cancellation workflow.');
      }
      if (original.voidedAt != null) {
        throw StateError('Receipt is already voided.');
      }
      final refunds = await (db.select(
        db.refunds,
      )..where((refund) => refund.paymentId.equals(paymentId))).get();
      if (refunds.isNotEmpty) {
        throw StateError(
          'A refunded receipt cannot be replaced. Reverse the refund separately.',
        );
      }
      final voidedAt = _instant(paidAt);
      await (db.update(
        db.payments,
      )..where((payment) => payment.id.equals(paymentId))).write(
        PaymentsCompanion(
          voidedAt: Value(voidedAt),
          voidReason: Value(reason.trim()),
        ),
      );
      await _insertPayment(
        subscriptionId: original.subscriptionId!,
        actor: actor,
        amountMinor: replacementAmountMinor,
        method: replacementMethod,
        paidAt: paidAt,
        id: replacementId,
      );
      await _record(
        actor: actor,
        action: 'replace',
        entityType: 'payment',
        entityId: replacementId,
        prior: {
          'original_payment_id': paymentId,
          'original_amount_minor': original.amountMinor,
        },
        next: {
          'voided_payment_id': paymentId,
          'replacement_payment_id': replacementId,
          'amount_minor': replacementAmountMinor,
          'method': replacementMethod.name,
          'paid_at': _instant(paidAt).toIso8601String(),
          'subscription_id': original.subscriptionId,
          'reason': reason.trim(),
        },
      );
    });
    return replacementId;
  }

  Future<void> adjustBalance({
    required String subscriptionId,
    required String actor,
    required int amountMinor,
    required bool waiver,
    required String reason,
    required bool authorized,
    required DateTime at,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersAdjustment);
    if (!authorized) {
      throw StateError('Financial adjustment requires authorization.');
    }
    if (amountMinor <= 0 || reason.trim().isEmpty) {
      throw ArgumentError('Adjustment and reason are required.');
    }
    final id = _id();
    await db.transaction(() async {
      await _subscription(subscriptionId);
      await db
          .into(db.financialAdjustments)
          .insert(
            FinancialAdjustmentsCompanion.insert(
              id: id,
              subscriptionId: subscriptionId,
              type: waiver ? 'waiver' : 'charge',
              amountMinor: amountMinor,
              reason: reason.trim(),
              actorId: actor,
              createdAt: _instant(at),
            ),
          );
      await _record(
        actor: actor,
        action: 'adjust',
        entityType: 'financial_adjustment',
        entityId: id,
        next: {
          'subscription_id': subscriptionId,
          'type': waiver ? 'waiver' : 'charge',
          'amount_minor': amountMinor,
          'reason': reason.trim(),
        },
      );
    });
  }

  Future<int> outstandingMinor(String subscriptionId) async {
    final subscription = await _subscription(subscriptionId);
    final payments = await (db.select(
      db.payments,
    )..where((p) => p.subscriptionId.equals(subscriptionId))).get();
    final validPaymentIds = payments
        .where((p) => p.voidedAt == null)
        .map((p) => p.id)
        .toSet();
    var netPaid = payments
        .where((p) => p.voidedAt == null)
        .fold<int>(0, (sum, p) => sum + p.amountMinor);
    final refunds = await (db.select(
      db.refunds,
    )..where((r) => r.subscriptionId.equals(subscriptionId))).get();
    netPaid -= refunds
        .where((r) => validPaymentIds.contains(r.paymentId))
        .fold<int>(0, (sum, r) => sum + r.amountMinor);
    final adjustments = await (db.select(
      db.financialAdjustments,
    )..where((a) => a.subscriptionId.equals(subscriptionId))).get();
    final waiver = adjustments
        .where((a) => a.type == 'waiver')
        .fold<int>(0, (sum, a) => sum + a.amountMinor);
    final charges = adjustments
        .where((a) => a.type == 'charge')
        .fold<int>(0, (sum, a) => sum + a.amountMinor);
    return (subscription.finalPriceMinor + charges - netPaid - waiver).clamp(
      0,
      1 << 62,
    );
  }

  Future<void> cancelSubscription({
    required String subscriptionId,
    required String actor,
    required DateTime effectiveAt,
    required String reason,
  }) async {
    await _requirePermission(
      actor,
      AppPermissionCatalog.membersSubscriptionCancel,
    );
    if (reason.trim().isEmpty) {
      throw ArgumentError('Cancellation reason is required.');
    }
    await db.transaction(() async {
      final sub = await _subscription(subscriptionId);
      if (sub.status == 'cancelled') {
        throw StateError('Subscription is already cancelled.');
      }
      final when = _instant(effectiveAt);
      await (db.update(
        db.subscriptions,
      )..where((s) => s.id.equals(subscriptionId))).write(
        SubscriptionsCompanion(
          status: const Value('cancelled'),
          cancelledEffectiveAt: Value(when),
          cancellationReason: Value(reason.trim()),
          rowVersion: Value(sub.rowVersion + 1),
        ),
      );
      await _record(
        actor: actor,
        action: 'cancel',
        entityType: 'subscription',
        entityId: subscriptionId,
        prior: {'status': sub.status},
        next: {
          'status': 'cancelled',
          'effective_at': when.toIso8601String(),
          'reason': reason.trim(),
        },
      );
    });
  }

  Future<void> restoreSubscription({
    required String subscriptionId,
    required String actor,
    required DateTime now,
    required bool authorized,
  }) async {
    await _requirePermission(
      actor,
      AppPermissionCatalog.membersSubscriptionRestore,
    );
    if (!authorized) throw StateError('Restoration requires authorization.');
    await db.transaction(() async {
      final sub = await _subscription(subscriptionId);
      if (sub.status != 'cancelled') {
        throw StateError('Only cancelled subscriptions can be restored.');
      }
      final siblings = await (db.select(
        db.subscriptions,
      )..where((s) => s.memberId.equals(sub.memberId))).get();
      if (siblings.any(
        (s) =>
            s.id != sub.id &&
            s.status != 'cancelled' &&
            rangesOverlap(
              sub.startDate,
              sub.endDateInclusive,
              s.startDate,
              s.endDateInclusive,
            ),
      )) {
        throw StateError(
          'Restoration would overlap another booked subscription.',
        );
      }
      final status = _businessClock.cairoDate(now).isBefore(sub.startDate)
          ? 'queued'
          : 'active';
      await (db.update(
        db.subscriptions,
      )..where((s) => s.id.equals(subscriptionId))).write(
        SubscriptionsCompanion(
          status: Value(status),
          cancelledEffectiveAt: const Value(null),
          cancellationReason: const Value(null),
          rowVersion: Value(sub.rowVersion + 1),
        ),
      );
      await _record(
        actor: actor,
        action: 'restore',
        entityType: 'subscription',
        entityId: subscriptionId,
        prior: {'status': 'cancelled'},
        next: {'status': status},
      );
    });
  }

  Future<String> createFreeze({
    required String memberId,
    required String subscriptionId,
    required DateTime startDate,
    required DateTime endDate,
    required DateTime today,
    required String actor,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersFreeze);
    final id = _id();
    await db.transaction(() async {
      final sub = await _subscription(subscriptionId);
      if (sub.memberId != memberId || sub.status != 'active') {
        throw StateError(
          'Only the member’s active subscription can be frozen.',
        );
      }
      final start = dateOnly(startDate),
          end = dateOnly(endDate),
          current = _businessClock.cairoDate(today);
      if (start.isAfter(end) ||
          start.isAfter(current) ||
          start.isBefore(sub.startDate) ||
          end.isAfter(sub.endDateInclusive) ||
          current.isAfter(sub.endDateInclusive)) {
        throw StateError(
          'Freeze must start now or earlier within the active membership.',
        );
      }
      final priorFreezes =
          await (db.select(db.membershipFreezes)..where(
                (f) =>
                    f.memberId.equals(memberId) &
                    f.status.isNotValue('cancelled'),
              ))
              .get();
      if (priorFreezes.length >= 3) {
        throw StateError('Lifetime freeze limit of three has been reached.');
      }
      if (priorFreezes.any(
        (f) =>
            f.status == 'active' &&
            rangesOverlap(start, end, f.startDate, f.endDate),
      )) {
        throw StateError('Freeze overlaps another freeze.');
      }
      await db
          .into(db.membershipFreezes)
          .insert(
            MembershipFreezesCompanion.insert(
              id: id,
              memberId: memberId,
              subscriptionId: subscriptionId,
              startDate: start,
              endDate: end,
              createdBy: actor,
              createdAt: _instant(today),
            ),
          );
      await _record(
        actor: actor,
        action: 'create',
        entityType: 'membership_freeze',
        entityId: id,
        next: {
          'member_id': memberId,
          'subscription_id': subscriptionId,
          'start_date': _dateKey(start),
          'end_date': _dateKey(end),
          'extends_expiry': false,
        },
      );
    });
    return id;
  }

  Future<void> cancelFreeze({
    required String freezeId,
    required String actor,
    required String reason,
    required DateTime at,
    required bool authorized,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersFreezeCancel);
    if (!authorized) {
      throw StateError('Freeze cancellation requires authorization.');
    }
    if (reason.trim().isEmpty) {
      throw ArgumentError('Freeze cancellation reason is required.');
    }
    await db.transaction(() async {
      final freeze = await (db.select(
        db.membershipFreezes,
      )..where((f) => f.id.equals(freezeId))).getSingle();
      if (freeze.status != 'active') {
        throw StateError('Only an active freeze can be cancelled.');
      }
      await (db.update(
        db.membershipFreezes,
      )..where((f) => f.id.equals(freezeId))).write(
        MembershipFreezesCompanion(
          status: const Value('cancelled'),
          cancelledBy: Value(actor),
          cancelReason: Value(reason.trim()),
          cancelledAt: Value(_instant(at)),
        ),
      );
      await _record(
        actor: actor,
        action: 'cancel',
        entityType: 'membership_freeze',
        entityId: freezeId,
        prior: {'status': 'active'},
        next: {
          'status': 'cancelled',
          'reason': reason.trim(),
          'cancelled_at': _instant(at).toIso8601String(),
          'opportunity_returned': true,
        },
      );
    });
  }

  Future<void> resumeFreeze({
    required String freezeId,
    required String actor,
    required DateTime at,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.membersFreeze);
    final today = dateOnly(at);
    await db.transaction(() async {
      final freeze = await (db.select(
        db.membershipFreezes,
      )..where((f) => f.id.equals(freezeId))).getSingle();
      if (freeze.status != 'active') {
        throw StateError('Only an active freeze can be resumed.');
      }
      if (today.isBefore(freeze.startDate) || today.isAfter(freeze.endDate)) {
        throw StateError('Only a currently effective freeze can be resumed.');
      }
      await (db.update(db.membershipFreezes)
            ..where((f) => f.id.equals(freezeId)))
          .write(const MembershipFreezesCompanion(status: Value('resumed')));
      await _record(
        actor: actor,
        action: 'resume',
        entityType: 'membership_freeze',
        entityId: freezeId,
        prior: {'status': 'active'},
        next: {
          'status': 'resumed',
          'resumed_at': _instant(at).toIso8601String(),
          'opportunity_returned': false,
        },
      );
    });
  }

  Future<String> checkIn({
    required String memberId,
    required DateTime instant,
    required DateTime businessDate,
    required String actor,
    String? overrideReasonCode,
    required bool authorizedOverride,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.attendanceCheckIn);
    if (authorizedOverride) {
      await _requirePermission(actor, AppPermissionCatalog.attendanceOverride);
    }
    final id = _id();
    await db.transaction(() async {
      final member = await _member(memberId);
      if (member.archivedAt != null) {
        throw StateError('Archived members cannot check in.');
      }
      final day = dateOnly(businessDate);
      final subscriptions = await (db.select(
        db.subscriptions,
      )..where((s) => s.memberId.equals(memberId))).get();
      final checkedAt = _instant(instant);
      final subscription = subscriptions
          .where(
            (s) =>
                (s.status != 'cancelled' ||
                    (s.cancelledEffectiveAt != null &&
                        checkedAt.isBefore(s.cancelledEffectiveAt!))) &&
                !s.startDate.isAfter(day) &&
                !s.endDateInclusive.isBefore(day),
          )
          .fold<Subscription?>(
            null,
            (best, s) =>
                best == null || s.startDate.isAfter(best.startDate) ? s : best,
          );
      final freezes =
          await (db.select(db.membershipFreezes)..where(
                (f) => f.memberId.equals(memberId) & f.status.equals('active'),
              ))
              .get();
      final frozen = freezes.any(
        (f) => rangesOverlap(f.startDate, f.endDate, day, day),
      );
      final eligible = subscription != null && !frozen;
      if (!eligible) {
        if (!authorizedOverride) {
          throw StateError('Membership is expired, frozen, or unavailable.');
        }
        if (overrideReasonCode == null || overrideReasonCode.isEmpty) {
          throw StateError('Choose an approved override reason.');
        }
        final reason =
            await (db.select(db.attendanceOverrideReasons)..where(
                  (r) =>
                      r.code.equals(overrideReasonCode) &
                      r.enabled.equals(true),
                ))
                .getSingleOrNull();
        if (reason == null) {
          throw StateError('Override reason is unavailable or not approved.');
        }
      } else if (overrideReasonCode != null) {
        throw StateError(
          'Override reason is only valid for ineligible membership.',
        );
      }
      final snapshot = jsonEncode({
        'eligible': eligible,
        'subscription_id': subscription?.id,
        'membership_status': subscription?.status ?? 'expired',
        'frozen': frozen,
        'checked_at': _instant(instant).toIso8601String(),
      });
      await db
          .into(db.attendanceVisits)
          .insert(
            AttendanceVisitsCompanion.insert(
              id: id,
              memberId: memberId,
              subscriptionId: Value(subscription?.id),
              businessDate: day,
              checkInAt: _instant(instant),
              autoCheckoutDueAt: _instant(
                instant,
              ).add(const Duration(minutes: 60)),
              staffId: actor,
              overrideReasonCode: Value(overrideReasonCode),
              overrideEligibilitySnapshot: Value(eligible ? null : snapshot),
            ),
          );
      await _record(
        actor: actor,
        action: 'check_in',
        entityType: 'attendance_visit',
        entityId: id,
        next: {
          'member_id': memberId,
          'subscription_id': subscription?.id,
          'business_date': _dateKey(day),
          'check_in_at': _instant(instant).toIso8601String(),
          'auto_checkout_due_at': _instant(
            instant,
          ).add(const Duration(minutes: 60)).toIso8601String(),
          'override_reason_code': overrideReasonCode,
          'eligibility_snapshot': eligible ? null : snapshot,
        },
      );
    });
    return id;
  }

  Future<bool> manualCheckout({
    required String visitId,
    required String actor,
    required DateTime at,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.attendanceCheckOut);
    return _closeVisit(
      visitId: visitId,
      actor: actor,
      checkoutAt: at,
      type: 'manual',
    );
  }

  Future<int> closeDueVisits({
    required DateTime now,
    required String systemActor,
  }) async {
    return db.transaction(() async {
      final due =
          await (db.select(db.attendanceVisits)..where(
                (v) =>
                    v.checkOutAt.isNull() &
                    v.autoCheckoutDueAt.isSmallerOrEqualValue(_instant(now)),
              ))
              .get();
      var closed = 0;
      for (final visit in due) {
        final changed =
            await (db.update(db.attendanceVisits)
                  ..where((v) => v.id.equals(visit.id) & v.checkOutAt.isNull()))
                .write(
                  AttendanceVisitsCompanion(
                    checkOutAt: Value(visit.autoCheckoutDueAt),
                    checkoutType: const Value('auto_estimated'),
                  ),
                );
        if (changed == 0) continue;
        closed++;
        await _record(
          actor: systemActor,
          action: 'auto_checkout',
          entityType: 'attendance_visit',
          entityId: visit.id,
          operationBranchId: visit.branchId,
          prior: {'check_out_at': null},
          next: {
            'check_out_at': visit.autoCheckoutDueAt.toIso8601String(),
            'checkout_type': 'auto_estimated',
          },
        );
      }
      return closed;
    });
  }

  Future<bool> _closeVisit({
    required String visitId,
    required String actor,
    required DateTime checkoutAt,
    required String type,
  }) async {
    return db.transaction(() async {
      final visit =
          await (db.select(db.attendanceVisits)..where(
                (v) => v.id.equals(visitId) & v.branchId.equals(branchId),
              ))
              .getSingle();
      if (visit.checkOutAt != null) return false;
      final requestedAt = _instant(checkoutAt);
      final afterDeadline =
          type == 'manual' && !requestedAt.isBefore(visit.autoCheckoutDueAt);
      final at = afterDeadline ? visit.autoCheckoutDueAt : requestedAt;
      final effectiveType = afterDeadline ? 'auto_estimated' : type;
      final effectiveActor = afterDeadline ? 'system:auto-checkout' : actor;
      if (at.isBefore(visit.checkInAt)) {
        throw ArgumentError('Checkout cannot precede check-in.');
      }
      final count =
          await (db.update(
            db.attendanceVisits,
          )..where((v) => v.id.equals(visitId) & v.checkOutAt.isNull())).write(
            AttendanceVisitsCompanion(
              checkOutAt: Value(at),
              checkoutType: Value(effectiveType),
            ),
          );
      if (count == 0) return false;
      await _record(
        actor: effectiveActor,
        action: 'checkout',
        entityType: 'attendance_visit',
        entityId: visitId,
        operationBranchId: visit.branchId,
        prior: {'check_out_at': null},
        next: {
          'check_out_at': at.toIso8601String(),
          'checkout_type': effectiveType,
        },
      );
      return true;
    });
  }

  Future<List<MembershipPlan>> listPackages({
    String query = '',
    bool includeInactive = false,
    bool includeArchived = false,
  }) =>
      (db.select(db.membershipPlans)
            ..where(
              (p) =>
                  (includeArchived
                      ? const Constant(true)
                      : p.archivedAt.isNull()) &
                  (includeInactive
                      ? const Constant(true)
                      : p.isActive.equals(true)),
            )
            ..where(
              (p) => query.trim().isEmpty
                  ? const Constant(true)
                  : p.nameAr.contains(query.trim()) |
                        p.code.contains(query.trim()),
            )
            ..orderBy([(p) => OrderingTerm.asc(p.nameAr)]))
          .get();

  Future<List<MembershipType>> listMembershipTypes({
    String query = '',
    bool includeInactive = false,
    bool includeArchived = false,
  }) =>
      (db.select(db.membershipTypes)
            ..where(
              (t) =>
                  (includeArchived
                      ? const Constant(true)
                      : t.archivedAt.isNull()) &
                  (includeInactive
                      ? const Constant(true)
                      : t.isActive.equals(true)),
            )
            ..where(
              (t) => query.trim().isEmpty
                  ? const Constant(true)
                  : t.nameAr.contains(query.trim()) |
                        t.code.contains(query.trim()),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.durationValue)]))
          .get();

  Future<List<PackagePriceEntry>> listPackagePrices({
    String query = '',
    bool includeInactive = true,
    bool includeArchived = false,
  }) async {
    final rows =
        await (db.select(db.planPrices).join([
                innerJoin(
                  db.membershipPlans,
                  db.membershipPlans.id.equalsExp(db.planPrices.planId),
                ),
                innerJoin(
                  db.membershipTypes,
                  db.membershipTypes.id.equalsExp(
                    db.planPrices.membershipTypeId,
                  ),
                ),
              ])
              ..where(
                includeArchived
                    ? const Constant(true)
                    : db.planPrices.archivedAt.isNull(),
              )
              ..where(
                includeInactive
                    ? const Constant(true)
                    : db.planPrices.isActive.equals(true),
              )
              ..where(
                query.trim().isEmpty
                    ? const Constant(true)
                    : db.membershipPlans.nameAr.contains(query.trim()) |
                          db.membershipTypes.nameAr.contains(query.trim()) |
                          db.membershipPlans.code.contains(query.trim()) |
                          db.membershipTypes.code.contains(query.trim()),
              )
              ..orderBy([
                OrderingTerm.asc(db.membershipPlans.nameAr),
                OrderingTerm.asc(db.membershipTypes.durationValue),
              ]))
            .get();
    return rows
        .map(
          (row) => PackagePriceEntry(
            plan: row.readTable(db.membershipPlans),
            type: row.readTable(db.membershipTypes),
            price: row.readTable(db.planPrices),
          ),
        )
        .toList(growable: false);
  }

  Future<String> createPackage({
    required String actor,
    required String code,
    required String nameAr,
    String? description,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.packagesCreate);
    _validateCatalogText(code, nameAr);
    final id = _id();
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await db
          .into(db.membershipPlans)
          .insert(
            MembershipPlansCompanion.insert(
              id: id,
              code: code.trim(),
              nameAr: nameAr.trim(),
              description: Value(_optionalText(description)),
              defaultPriceMinor: 0,
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await _record(
        actor: actor,
        action: 'create',
        entityType: 'membership_plan',
        entityId: id,
        next: {
          'code': code.trim(),
          'name_ar': nameAr.trim(),
          'description': _optionalText(description),
        },
      );
    });
    return id;
  }

  Future<void> updatePackage({
    required String actor,
    required String id,
    required String code,
    required String nameAr,
    String? description,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.packagesEdit);
    _validateCatalogText(code, nameAr);
    await db.transaction(() async {
      final old = await _package(id);
      if (old.archivedAt != null) {
        throw StateError('Archived packages cannot be edited.');
      }
      final next = {
        'code': code.trim(),
        'name_ar': nameAr.trim(),
        'description': _optionalText(description),
      };
      await (db.update(
        db.membershipPlans,
      )..where((p) => p.id.equals(id))).write(
        MembershipPlansCompanion(
          code: Value(code.trim()),
          nameAr: Value(nameAr.trim()),
          description: Value(_optionalText(description)),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
      await _record(
        actor: actor,
        action: 'update',
        entityType: 'membership_plan',
        entityId: id,
        prior: {
          'code': old.code,
          'name_ar': old.nameAr,
          'description': old.description,
        },
        next: next,
      );
    });
  }

  Future<void> setPackageActive({
    required String actor,
    required String id,
    required bool active,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.packagesStatus);
    await db.transaction(() async {
      final old = await _package(id);
      if (old.archivedAt != null && active) {
        throw StateError('Archived packages cannot be activated.');
      }
      if (old.isActive == active) return;
      await (db.update(
        db.membershipPlans,
      )..where((p) => p.id.equals(id))).write(
        MembershipPlansCompanion(
          isActive: Value(active),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
      await _record(
        actor: actor,
        action: active ? 'activate' : 'deactivate',
        entityType: 'membership_plan',
        entityId: id,
        prior: {'is_active': old.isActive},
        next: {'is_active': active},
      );
    });
  }

  Future<void> deleteOrArchivePackage({
    required String actor,
    required String id,
  }) async {
    await _requireActiveStaff(actor);
    await db.transaction(() async {
      final old = await _package(id);
      final referenced =
          await (db.selectOnly(db.subscriptions)
                ..addColumns([db.subscriptions.id.count()])
                ..where(db.subscriptions.planId.equals(id)))
              .map((r) => r.read(db.subscriptions.id.count()) ?? 0)
              .getSingle();
      final now = DateTime.now().toUtc();
      final sessionReferences = await (db.select(
        db.sessionPrices,
      )..where((p) => p.planId.equals(id))).get();
      await _requirePermission(
        actor,
        AppPermissionCatalog.packagesDeleteArchive,
      );
      if (referenced > 0 || sessionReferences.isNotEmpty) {
        await (db.update(
          db.membershipPlans,
        )..where((p) => p.id.equals(id))).write(
          MembershipPlansCompanion(
            isActive: const Value(false),
            archivedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
        await _record(
          actor: actor,
          action: 'archive',
          entityType: 'membership_plan',
          entityId: id,
          prior: {'is_active': old.isActive, 'archived_at': null},
          next: {'is_active': false, 'archived_at': now.toIso8601String()},
        );
      } else {
        final unusedPrices = await (db.select(
          db.planPrices,
        )..where((p) => p.planId.equals(id))).get();
        for (final price in unusedPrices) {
          await _record(
            actor: actor,
            action: 'delete',
            entityType: 'plan_price',
            entityId: price.id,
            prior: {
              'plan_id': price.planId,
              'membership_type_id': price.membershipTypeId,
              'price_minor': price.priceMinor,
            },
            next: {'deleted': true, 'reason': 'parent_package_deleted'},
          );
        }
        await (db.delete(
          db.planPrices,
        )..where((p) => p.planId.equals(id))).go();
        await (db.delete(
          db.membershipPlans,
        )..where((p) => p.id.equals(id))).go();
        await _record(
          actor: actor,
          action: 'delete',
          entityType: 'membership_plan',
          entityId: id,
          prior: {'code': old.code, 'name_ar': old.nameAr},
          next: {'deleted': true},
        );
      }
    });
  }

  Future<String> createMembershipType({
    required String actor,
    required String code,
    required String nameAr,
    required String durationUnit,
    required int durationValue,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.typesCreate);
    _validateCatalogText(code, nameAr);
    _validateDuration(durationUnit, durationValue);
    final id = _id();
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await db
          .into(db.membershipTypes)
          .insert(
            MembershipTypesCompanion.insert(
              id: id,
              code: code.trim(),
              nameAr: nameAr.trim(),
              durationUnit: durationUnit,
              durationValue: durationValue,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _record(
        actor: actor,
        action: 'create',
        entityType: 'membership_type',
        entityId: id,
        next: {
          'code': code.trim(),
          'name_ar': nameAr.trim(),
          'duration_unit': durationUnit,
          'duration_value': durationValue,
        },
      );
    });
    return id;
  }

  Future<void> updateMembershipType({
    required String actor,
    required String id,
    required String code,
    required String nameAr,
    required String durationUnit,
    required int durationValue,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.typesEdit);
    _validateCatalogText(code, nameAr);
    _validateDuration(durationUnit, durationValue);
    await db.transaction(() async {
      final old = await _membershipType(id);
      if (old.archivedAt != null) {
        throw StateError('Archived membership types cannot be edited.');
      }
      await (db.update(
        db.membershipTypes,
      )..where((t) => t.id.equals(id))).write(
        MembershipTypesCompanion(
          code: Value(code.trim()),
          nameAr: Value(nameAr.trim()),
          durationUnit: Value(durationUnit),
          durationValue: Value(durationValue),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
      await _record(
        actor: actor,
        action: 'update',
        entityType: 'membership_type',
        entityId: id,
        prior: {
          'code': old.code,
          'name_ar': old.nameAr,
          'duration_unit': old.durationUnit,
          'duration_value': old.durationValue,
        },
        next: {
          'code': code.trim(),
          'name_ar': nameAr.trim(),
          'duration_unit': durationUnit,
          'duration_value': durationValue,
        },
      );
    });
  }

  Future<void> setMembershipTypeActive({
    required String actor,
    required String id,
    required bool active,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.typesStatus);
    await db.transaction(() async {
      final old = await _membershipType(id);
      if (old.archivedAt != null && active) {
        throw StateError('Archived membership types cannot be activated.');
      }
      if (old.isActive == active) return;
      await (db.update(
        db.membershipTypes,
      )..where((t) => t.id.equals(id))).write(
        MembershipTypesCompanion(
          isActive: Value(active),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
      await _record(
        actor: actor,
        action: active ? 'activate' : 'deactivate',
        entityType: 'membership_type',
        entityId: id,
        prior: {'is_active': old.isActive},
        next: {'is_active': active},
      );
    });
  }

  Future<void> deleteOrArchiveMembershipType({
    required String actor,
    required String id,
  }) async {
    await _requireActiveStaff(actor);
    await db.transaction(() async {
      final old = await _membershipType(id);
      final referenced =
          await (db.selectOnly(db.subscriptions)
                ..addColumns([db.subscriptions.id.count()])
                ..where(db.subscriptions.membershipTypeId.equals(id)))
              .map((r) => r.read(db.subscriptions.id.count()) ?? 0)
              .getSingle();
      await _requirePermission(actor, AppPermissionCatalog.typesDeleteArchive);
      final now = DateTime.now().toUtc();
      if (referenced > 0) {
        await (db.update(
          db.membershipTypes,
        )..where((t) => t.id.equals(id))).write(
          MembershipTypesCompanion(
            isActive: const Value(false),
            archivedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
        await _record(
          actor: actor,
          action: 'archive',
          entityType: 'membership_type',
          entityId: id,
          prior: {'is_active': old.isActive, 'archived_at': null},
          next: {'is_active': false, 'archived_at': now.toIso8601String()},
        );
      } else {
        final unusedPrices = await (db.select(
          db.planPrices,
        )..where((p) => p.membershipTypeId.equals(id))).get();
        for (final price in unusedPrices) {
          await _record(
            actor: actor,
            action: 'delete',
            entityType: 'plan_price',
            entityId: price.id,
            prior: {
              'plan_id': price.planId,
              'membership_type_id': price.membershipTypeId,
              'price_minor': price.priceMinor,
            },
            next: {'deleted': true, 'reason': 'parent_type_deleted'},
          );
        }
        await (db.delete(
          db.planPrices,
        )..where((p) => p.membershipTypeId.equals(id))).go();
        await (db.delete(
          db.membershipTypes,
        )..where((t) => t.id.equals(id))).go();
        await _record(
          actor: actor,
          action: 'delete',
          entityType: 'membership_type',
          entityId: id,
          prior: {'code': old.code, 'name_ar': old.nameAr},
          next: {'deleted': true},
        );
      }
    });
  }

  Future<String> createPrice({
    required String actor,
    required String planId,
    required String membershipTypeId,
    required int priceMinor,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.pricesCreate);
    if (priceMinor < 0) throw ArgumentError('Price cannot be negative.');
    final id = _id();
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      final plan = await _package(planId);
      final type = await _membershipType(membershipTypeId);
      if (!plan.isActive ||
          plan.archivedAt != null ||
          !type.isActive ||
          type.archivedAt != null) {
        throw StateError(
          'An inactive or archived package/type cannot be priced.',
        );
      }
      final exists =
          await (db.select(db.planPrices)..where(
                (p) =>
                    p.planId.equals(planId) &
                    p.membershipTypeId.equals(membershipTypeId) &
                    p.isActive.equals(true) &
                    p.archivedAt.isNull(),
              ))
              .getSingleOrNull();
      if (exists != null) {
        throw StateError(
          'An active price already exists for this package and duration.',
        );
      }
      await db
          .into(db.planPrices)
          .insert(
            PlanPricesCompanion.insert(
              id: id,
              planId: planId,
              membershipTypeId: membershipTypeId,
              priceMinor: priceMinor,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _record(
        actor: actor,
        action: 'create',
        entityType: 'plan_price',
        entityId: id,
        next: {
          'plan_id': planId,
          'membership_type_id': membershipTypeId,
          'price_minor': priceMinor,
        },
      );
    });
    return id;
  }

  Future<String?> updatePrice({
    required String actor,
    required String id,
    required int priceMinor,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.pricesEdit);
    if (priceMinor < 0) throw ArgumentError('Price cannot be negative.');
    var resultId = id;
    await db.transaction(() async {
      final old = await (db.select(
        db.planPrices,
      )..where((p) => p.id.equals(id))).getSingle();
      if (old.archivedAt != null) {
        throw StateError('Archived prices cannot be edited.');
      }
      final now = DateTime.now().toUtc();
      final referenced =
          await (db.selectOnly(db.subscriptions)
                ..addColumns([db.subscriptions.id.count()])
                ..where(db.subscriptions.planPriceId.equals(id)))
              .map((r) => r.read(db.subscriptions.id.count()) ?? 0)
              .getSingle();
      if (referenced > 0) {
        await (db.update(db.planPrices)..where((p) => p.id.equals(id))).write(
          PlanPricesCompanion(
            isActive: const Value(false),
            archivedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
        resultId = _id();
        await db
            .into(db.planPrices)
            .insert(
              PlanPricesCompanion.insert(
                id: resultId,
                planId: old.planId,
                membershipTypeId: old.membershipTypeId,
                priceMinor: priceMinor,
                createdAt: now,
                updatedAt: now,
              ),
            );
        await _record(
          actor: actor,
          action: 'archive',
          entityType: 'plan_price',
          entityId: id,
          prior: {'price_minor': old.priceMinor},
          next: {'archived': true, 'superseded_by': resultId},
        );
        await _record(
          actor: actor,
          action: 'create',
          entityType: 'plan_price',
          entityId: resultId,
          next: {
            'plan_id': old.planId,
            'membership_type_id': old.membershipTypeId,
            'price_minor': priceMinor,
          },
        );
      } else {
        await (db.update(db.planPrices)..where((p) => p.id.equals(id))).write(
          PlanPricesCompanion(
            priceMinor: Value(priceMinor),
            updatedAt: Value(now),
          ),
        );
        await _record(
          actor: actor,
          action: 'update',
          entityType: 'plan_price',
          entityId: id,
          prior: {'price_minor': old.priceMinor},
          next: {'price_minor': priceMinor},
        );
      }
    });
    return resultId;
  }

  Future<void> setPriceActive({
    required String actor,
    required String id,
    required bool active,
  }) async {
    await _requirePermission(actor, AppPermissionCatalog.pricesStatus);
    await db.transaction(() async {
      final old = await (db.select(
        db.planPrices,
      )..where((p) => p.id.equals(id))).getSingle();
      if (old.archivedAt != null && active) {
        throw StateError('Archived prices cannot be reactivated.');
      }
      if (old.isActive == active) return;
      if (active) {
        final conflict =
            await (db.select(db.planPrices)..where(
                  (p) =>
                      p.id.isNotValue(id) &
                      p.planId.equals(old.planId) &
                      p.membershipTypeId.equals(old.membershipTypeId) &
                      p.isActive.equals(true) &
                      p.archivedAt.isNull(),
                ))
                .getSingleOrNull();
        if (conflict != null) {
          throw StateError(
            'Deactivate or archive the current price before reactivating this price.',
          );
        }
      }
      await (db.update(db.planPrices)..where((p) => p.id.equals(id))).write(
        PlanPricesCompanion(
          isActive: Value(active),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
      await _record(
        actor: actor,
        action: active ? 'activate' : 'deactivate',
        entityType: 'plan_price',
        entityId: id,
        prior: {'is_active': old.isActive},
        next: {'is_active': active},
      );
    });
  }

  Future<void> deleteOrArchivePrice({
    required String actor,
    required String id,
  }) async {
    await _requireActiveStaff(actor);
    await db.transaction(() async {
      final old = await (db.select(
        db.planPrices,
      )..where((p) => p.id.equals(id))).getSingle();
      final referenced =
          await (db.selectOnly(db.subscriptions)
                ..addColumns([db.subscriptions.id.count()])
                ..where(db.subscriptions.planPriceId.equals(id)))
              .map((r) => r.read(db.subscriptions.id.count()) ?? 0)
              .getSingle();
      await _requirePermission(actor, AppPermissionCatalog.pricesDeleteArchive);
      if (referenced > 0) {
        final now = DateTime.now().toUtc();
        await (db.update(db.planPrices)..where((p) => p.id.equals(id))).write(
          PlanPricesCompanion(
            isActive: const Value(false),
            archivedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
        await _record(
          actor: actor,
          action: 'archive',
          entityType: 'plan_price',
          entityId: id,
          prior: {'is_active': old.isActive},
          next: {'is_active': false, 'archived_at': now.toIso8601String()},
        );
      } else {
        await (db.delete(db.planPrices)..where((p) => p.id.equals(id))).go();
        await _record(
          actor: actor,
          action: 'delete',
          entityType: 'plan_price',
          entityId: id,
          prior: {
            'plan_id': old.planId,
            'membership_type_id': old.membershipTypeId,
            'price_minor': old.priceMinor,
          },
          next: {'deleted': true},
        );
      }
    });
  }

  Future<MembershipPlan> _package(String id) => (db.select(
    db.membershipPlans,
  )..where((p) => p.id.equals(id))).getSingle();

  Future<MembershipType> _membershipType(String id) => (db.select(
    db.membershipTypes,
  )..where((t) => t.id.equals(id))).getSingle();

  static void _validateCatalogText(String code, String name) {
    if (code.trim().isEmpty ||
        name.trim().isEmpty ||
        !RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(code.trim())) {
      throw ArgumentError('A valid code and Arabic display name are required.');
    }
  }

  static void _validateDuration(String unit, int value) {
    if (!{'days', 'months'}.contains(unit) || value <= 0 || value > 120) {
      throw ArgumentError(
        'Duration must be a positive number of days or months.',
      );
    }
  }

  static String? _optionalText(String? text) =>
      text == null || text.trim().isEmpty ? null : text.trim();

  Future<Member> _member(String id) => (db.select(
    db.members,
  )..where((m) => m.id.equals(id) & m.branchId.equals(branchId))).getSingle();

  Future<Subscription> _subscription(String id) => (db.select(
    db.subscriptions,
  )..where((s) => s.id.equals(id) & s.branchId.equals(branchId))).getSingle();

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
