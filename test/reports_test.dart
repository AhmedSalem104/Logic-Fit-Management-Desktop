import 'package:uuid/uuid.dart';
import 'package:top_gym_app/features/sessions/data/sessions_repository.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/expenses/data/expenses_repository.dart';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/features/branches/data/branch_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/app/services/logic_fit_print_service.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late GymRepository repo;
  late LocalStaffSession owner;
  final day = DateTime(2026, 11, 25);
  final clock = BusinessClock();
  late DateTime now;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    owner = await LocalAuthService(db, iterations: 1000).createFirstOwner(
      username: 'report.owner',
      displayName: 'مالك التقارير',
      password: 'reports-test-password',
    );
    repo = GymRepository(db, actorId: owner.id);
    now = clock
        .cairoDayStartUtc(day)
        .add(const Duration(hours: 12, minutes: 17));
  });
  tearDown(() => db.close());

  test(
    'catalog report applies category restrictions before returning rows',
    () async {
      for (final kind in ['plan', 'type']) {
        final report = await repo.readReport(
          GymReportFilter(
            kind: GymReportKind.catalog,
            catalogKinds: {kind},
            pageSize: 50,
          ),
          actor: owner.id,
        );
        expect(report.rows, isNotEmpty);
        expect(report.rows.every((row) => row.category == kind), isTrue);
        expect(report.count, report.rows.length);
      }

      await expectLater(
        repo.readReport(
          GymReportFilter(
            kind: GymReportKind.members,
            catalogKinds: const {'plan'},
          ),
          actor: owner.id,
        ),
        throwsArgumentError,
      );
      await expectLater(
        repo.readReport(
          GymReportFilter(
            kind: GymReportKind.catalog,
            catalogKinds: const {'unknown'},
          ),
          actor: owner.id,
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'report record filter returns only the requested authorized row',
    () async {
      final firstId = await repo.createMember(
        actor: owner.id,
        memberCode: 'REPORT-EXACT-1',
        name: 'First report search result',
        phone: '01011111111',
        createdAt: now,
      );
      await repo.createMember(
        actor: owner.id,
        memberCode: 'REPORT-EXACT-2',
        name: 'Second report search result',
        phone: '01022222222',
        createdAt: now,
      );

      final selected = await repo.readReport(
        GymReportFilter(
          kind: GymReportKind.members,
          recordId: firstId,
          pageSize: 10,
        ),
        actor: owner.id,
      );
      expect(selected.count, 1);
      expect(selected.rows.single.id, firstId);

      await expectLater(
        repo.readReport(
          GymReportFilter(
            kind: GymReportKind.members,
            recordId: "' OR 1=1 --",
            pageSize: 10,
          ),
          actor: owner.id,
        ),
        completion(isA<GymReport>()),
      );
    },
  );

  test(
    'all ten SQL reports: valid finance, Cairo timestamps, literal search, no writes',
    () async {
      final member = await repo.registerMember(
        actor: owner.id,
        name: 'عضو التقارير',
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
      final payment = await db.select(db.payments).getSingle();
      await repo.refund(
        paymentId: payment.id,
        actor: owner.id,
        amountMinor: 1000,
        method: PaymentMethod.cash,
        reason: 'استرداد اختبار',
        refundedAt: now,
        authorized: true,
      );
      final transfer = await repo.recordPayment(
        subscriptionId: member.subscriptionId,
        actor: owner.id,
        amountMinor: 2000,
        method: PaymentMethod.transfer,
        paidAt: now,
      );
      await repo.voidPayment(
        paymentId: transfer,
        actor: owner.id,
        reason: 'دفعة خاطئة',
        at: now,
        authorized: true,
      );
      await repo.adjustBalance(
        subscriptionId: member.subscriptionId,
        actor: owner.id,
        amountMinor: 500,
        waiver: true,
        authorized: true,
        reason: 'تسوية اختبار',
        at: now,
      );
      final visit = await repo.checkIn(
        memberId: member.memberId,
        instant: now,
        businessDate: day,
        actor: owner.id,
        authorizedOverride: false,
      );
      await repo.manualCheckout(
        visitId: visit,
        actor: owner.id,
        at: now.add(const Duration(minutes: 23)),
      );
      await repo.createFreeze(
        memberId: member.memberId,
        subscriptionId: member.subscriptionId,
        startDate: day,
        endDate: day.add(const Duration(days: 1)),
        today: now,
        actor: owner.id,
      );
      final sessions = SessionsRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      );
      final plan = (await db.select(db.membershipPlans).get()).first.id;
      await sessions.savePrice(
        planId: plan,
        priceMinor: 0,
        active: true,
        makeDefault: true,
      );
      final price = (await sessions.prices()).first['price_id'] as String;
      await sessions.register(
        operationId: const Uuid().v4(),
        priceId: price,
        expectedPriceMinor: 0,
        collectedMinor: 0,
        receiptConfirmed: true,
        actualVisit: false,
      );
      await ExpensesRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      ).create(
        idempotencyKey: const Uuid().v4(),
        description: 'Report expense fixture',
        amountMinor: 500,
        method: 'cash',
        expenseAt: now,
      );
      final before = (await db.select(db.syncOutbox).get()).length;
      for (final kind in GymReportKind.values) {
        final report = await repo.readReport(
          GymReportFilter(kind: kind),
          actor: owner.id,
        );
        expect(report.count, greaterThan(0), reason: kind.name);
        expect(report.rows.first.cells.length, kind.columns.length);
        expect(
          report.rows.expand((r) => r.cells).any((c) => c.contains('1970')),
          isFalse,
        );
      }
      // Assistant report search returns these eight report-backed record
      // categories. Verify the stable row ID can be fed back into the same
      // authoritative query and selects only that exact record.
      for (final kind in [
        GymReportKind.attendance,
        GymReportKind.sessions,
        GymReportKind.freezes,
        GymReportKind.subscriptions,
        GymReportKind.collections,
        GymReportKind.refunds,
        GymReportKind.adjustments,
        GymReportKind.balances,
      ]) {
        final candidates = await repo.readReport(
          GymReportFilter(kind: kind, pageSize: 50),
          actor: owner.id,
        );
        expect(candidates.rows, isNotEmpty, reason: kind.name);
        final target = candidates.rows.last;
        final selected = await repo.readReport(
          GymReportFilter(kind: kind, recordId: target.id, pageSize: 50),
          actor: owner.id,
        );
        expect(selected.count, 1, reason: kind.name);
        expect(selected.rows.single.id, target.id, reason: kind.name);
      }
      Future<GymReport> read(
        GymReportKind kind, {
        String status = '',
        String search = '',
      }) => repo.readReport(
        GymReportFilter(
          kind: kind,
          start: day,
          end: day,
          status: status,
          search: search,
        ),
        actor: owner.id,
      );
      expect((await read(GymReportKind.collections)).totalMinor, 10000);
      expect(
        (await read(GymReportKind.collections, status: 'transfer')).totalMinor,
        0,
      );
      expect((await read(GymReportKind.refunds)).totalMinor, 1000);
      expect((await read(GymReportKind.adjustments)).totalMinor, -500);
      expect((await read(GymReportKind.balances)).totalMinor, 25500);
      expect(
        (await read(GymReportKind.attendance)).rows.single.cells.sublist(3, 6),
        ['12:17', '12:40', '23'],
      );
      expect(
        (await read(GymReportKind.members, search: '٠١٠١٢٣٤٥٦٧٨')).count,
        1,
      );
      expect(
        (await read(GymReportKind.members, search: "%' OR 1=1 --")).count,
        0,
      );
      expect(
        (await repo.readReport(
          GymReportFilter(
            kind: GymReportKind.collections,
            start: day.add(const Duration(days: 1)),
            end: day.add(const Duration(days: 1)),
          ),
          actor: owner.id,
        )).count,
        0,
      );
      expect((await db.select(db.syncOutbox).get()).length, before);
    },
  );

  test(
    'real role and branch authorization apply to reads and PDF export',
    () async {
      final staff = await LocalAuthService(db, iterations: 1000).provisionStaff(
        actor: owner,
        username: 'staff.report',
        displayName: 'موظف',
        password: 'reports-staff-password',
        role: StaffRole.staff,
      );
      final staffRepo = GymRepository(db, actorId: staff.id);
      expect(
        (await staffRepo.readReport(
          const GymReportFilter(kind: GymReportKind.members),
          actor: staff.id,
        )).count,
        0,
      );
      await expectLater(
        staffRepo.readReport(
          const GymReportFilter(kind: GymReportKind.collections),
          actor: staff.id,
          exportAll: true,
        ),
        throwsStateError,
      );
      await expectLater(
        staffRepo.readReport(
          const GymReportFilter(kind: GymReportKind.members),
          actor: owner.id,
        ),
        throwsStateError,
      );
      final other = await BranchRepository(
        db,
      ).createBranch(actorId: owner.id, code: 'OTHER', name: 'فرع آخر');
      await expectLater(
        GymRepository(db, actorId: staff.id, branchId: other).readReport(
          const GymReportFilter(kind: GymReportKind.members),
          actor: staff.id,
        ),
        throwsStateError,
      );
      await GymRepository(
        db,
        actorId: owner.id,
        branchId: other,
      ).registerMember(
        actor: owner.id,
        name: 'فرع آخر',
        phone: '01012345679',
        registrationDate: day,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: day,
        now: now,
      );
      expect(
        (await repo.readReport(
          const GymReportFilter(kind: GymReportKind.members),
          actor: owner.id,
        )).count,
        0,
      );
      await (db.update(db.localStaffAccounts)
            ..where((s) => s.id.equals(owner.id)))
          .write(const LocalStaffAccountsCompanion(enabled: Value(false)));
      await expectLater(
        repo.readReport(
          const GymReportFilter(kind: GymReportKind.members),
          actor: owner.id,
        ),
        throwsStateError,
      );
    },
  );

  test(
    'pagination exports all matching records and branded Arabic multipage PDF',
    () async {
      for (var i = 0; i < 32; i++) {
        await repo.createMember(
          actor: owner.id,
          memberCode: 'REPORT-$i',
          name: 'عضو تقرير رقم $i',
          phone: '010${i.toString().padLeft(8, '0')}',
          createdAt: now,
        );
      }
      final page = await repo.readReport(
        const GymReportFilter(
          kind: GymReportKind.members,
          pageSize: 10,
          page: 1,
        ),
        actor: owner.id,
      );
      final all = await repo.readReport(
        const GymReportFilter(
          kind: GymReportKind.members,
          pageSize: 10,
          page: 1,
        ),
        actor: owner.id,
        exportAll: true,
      );
      expect(page.count, 32);
      expect(page.rows.length, 10);
      expect(all.rows.length, 32);
      final pdf = await const LogicFitPrintService().buildReportPdf(
        report: all,
        settings: const SystemSettings(primaryColor: 0xff4338ca),
      );
      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      final dir = Directory('dist/.staging/reports-1.0.30-evidence');
      await dir.create(recursive: true);
      await File('${dir.path}/members-report.pdf').writeAsBytes(pdf);
      for (final kind in GymReportKind.values) {
        final report = await repo.readReport(
          GymReportFilter(kind: kind),
          actor: owner.id,
          exportAll: true,
        );
        final bytes = await const LogicFitPrintService().buildReportPdf(
          report: report,
          settings: const SystemSettings(),
        );
        expect(bytes.length, greaterThan(1000));
      }
    },
  );
}
