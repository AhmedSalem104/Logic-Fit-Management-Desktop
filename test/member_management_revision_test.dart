import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/members_screen.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/app/widgets/member_management_components.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() => registerMemberManagementTests();

void registerMemberManagementTests({bool native = false}) {
  test(
    'audited corrections preserve history, versions, money, authorization and atomicity',
    () async {
      final f = await Fixture.create(fileBacked: true);
      addTearDown(f.close);
      final before = await f.details();
      final old = before.subscriptions.single;
      final initialOutbox = (await f.db.select(f.db.syncOutbox).get()).length;
      final staff = await f.auth.provisionStaff(
        actor: f.owner,
        username: 'limited',
        displayName: 'Staff',
        password: 'limited-password',
        role: StaffRole.staff,
      );
      Future<void> correct({
        String? actor,
        int? version,
        int price = 40000,
        String reason = 'تصحيح بيانات موثق',
        DateTime? start,
      }) => f.repo.correctSubscription(
        subscriptionId: old.id,
        actor: actor ?? f.owner.id,
        expectedVersion: version ?? old.rowVersion,
        planId: old.planId,
        membershipTypeId: old.membershipTypeId!,
        startDate: start ?? old.startDate,
        originalPriceMinor: price,
        reason: reason,
      );
      await expectLater(correct(actor: staff.id), throwsStateError);
      await expectLater(correct(reason: ''), throwsArgumentError);
      await expectLater(correct(price: 500), throwsStateError);
      await f.db.customStatement(
        "CREATE TRIGGER fail_correction BEFORE INSERT ON sync_outbox BEGIN SELECT RAISE(ABORT, 'test fault'); END",
      );
      await expectLater(correct(), throwsA(anything));
      expect((await f.details()).subscriptions.single.toJson(), old.toJson());
      await f.db.customStatement('DROP TRIGGER fail_correction');
      await correct();
      final updated = await f.details();
      expect(updated.subscriptions.single.id, old.id);
      expect(updated.subscriptions.single.originalPriceMinor, 40000);
      expect(
        updated.payments.map((p) => p.toJson()),
        before.payments.map((p) => p.toJson()),
      );
      expect(
        updated.refunds.map((p) => p.toJson()),
        before.refunds.map((p) => p.toJson()),
      );
      expect(
        (await f.db.select(f.db.syncOutbox).get()).length,
        initialOutbox + 1,
      );
      await expectLater(correct(), throwsStateError);
      final qr = updated.member.qrToken;
      await f.repo.updateMember(
        memberId: f.id,
        actor: f.owner.id,
        name: 'عضو معدل',
        phone: updated.member.phone,
        memberCode: 'CORRECTED-001',
        registrationDate: DateTime(2026, 1, 1),
        correctionReason: 'تصحيح تسجيل',
      );
      expect((await f.details()).member.qrToken, qr);
      expect((await f.details()).member.memberCode, 'CORRECTED-001');
      final path = f.path!;
      await f.db.close();
      f.closed = true;
      final reopened = AppDatabase.forTesting(NativeDatabase(File(path)));
      try {
        expect(
          (await reopened.select(reopened.members).get()).single.name,
          'عضو معدل',
        );
        expect(
          (await reopened.select(reopened.subscriptions).get()).single.id,
          old.id,
        );
        expect(
          (await reopened.select(reopened.payments).get()).length,
          before.payments.length,
        );
      } finally {
        await reopened.close();
      }
    },
  );

  testWidgets(
    'member tabs and dialogs: real SQLite, responsive, corrections and field validation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await (FontLoader(
        'Cairo',
      )..addFont(rootBundle.load('assets/fonts/Cairo-Variable.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      final f = await Fixture.create();
      addTearDown(f.close);
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(f.db)],
      );
      addTearDown(container.dispose);
      Future<void> mount(Brightness brightness) async {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: RepaintBoundary(
              key: const Key('capture'),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildTopGymTheme(brightness),
                builder: (context, child) => Directionality(
                  textDirection: TextDirection.rtl,
                  child: child!,
                ),
                home: Scaffold(
                  body: MembersScreen(
                    actorId: f.owner.id,
                    canManageFinance: true,
                    permissions: f.owner.permissionCodes,
                    onRefresh: () =>
                        container.invalidate(memberSummariesProvider),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> capture(String name) async {
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('capture')),
          );
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          final dir = Directory(
            'dist/.staging/member-management-1.0.28-evidence/${native ? 'windows' : 'widgets'}',
          )..createSync(recursive: true);
          await File(
            '${dir.path}/$name.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
        });
      }

      Future<void> enter(Finder finder, String text) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pump();
        await tester.enterText(finder, text);
        await tester.pumpAndSettle();
      }

      for (final brightness in Brightness.values) {
        for (final width in [1366.0, 1024.0, 600.0]) {
          tester.view.physicalSize = Size(width, 768);
          await mount(brightness);
          final button = find.byKey(Key('member-details-${f.id}'));
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          for (final tab in MemberManagementTabs.entries) {
            await tester.tap(
              find.byKey(ValueKey('member-detail-tab-${tab.$1}')),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '${tab.$1} $width $brightness',
            );
            await capture('${tab.$1}-${brightness.name}-${width.toInt()}');
          }
          await tester.tap(find.byTooltip('إغلاق').last);
          await tester.pumpAndSettle();
        }
      }
      tester.view.physicalSize = const Size(1024, 768);
      await mount(Brightness.light);
      await tester.ensureVisible(find.byKey(Key('member-details-${f.id}')));
      await tester.tap(find.byKey(Key('member-details-${f.id}')));
      await tester.pumpAndSettle();
      for (final action in ['تجديد', 'تجميد', 'تسوية مالية', 'دفعة']) {
        await tester.tap(find.text(action).first);
        await tester.pumpAndSettle();
        if (action == 'دفعة') {
          await tester.tap(find.text('جيم').last);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        await capture('action-$action');
        if (action == 'تسوية مالية' || action == 'دفعة') {
          await tester.tap(find.byKey(const Key('member-finance-submit')));
          await tester.pumpAndSettle();
          expect(find.text('أدخل مبلغًا صحيحًا أكبر من صفر'), findsOneWidget);
        }
        await tester.tap(find.text('إلغاء').last);
        await tester.pumpAndSettle();
      }
      final historyBefore = await f.details();
      await tester.tap(find.text('تعديل').first);
      await tester.pumpAndSettle();
      await capture('edit-profile');
      await enter(find.byKey(const Key('member-edit-name')), 'عضو بعد التصحيح');
      await tester.ensureVisible(
        find.byKey(const Key('member-edit-correct-subscription')),
      );
      await tester.tap(
        find.byKey(const Key('member-edit-correct-subscription')),
      );
      await tester.pumpAndSettle();
      await capture('subscription-correction');
      await enter(find.byKey(const Key('correction-base')), '400');
      await enter(
        find.byKey(const Key('correction-reason')),
        'تصحيح السعر المتفق عليه',
      );
      await tester.tap(find.byKey(const Key('correction-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('member-edit-save')));
      await tester.pumpAndSettle();
      final after = await f.details();
      expect(after.member.name, 'عضو بعد التصحيح');
      expect(after.subscriptions.single.finalPriceMinor, 40000);
      expect(
        after.payments.map((p) => p.toJson()),
        historyBefore.payments.map((p) => p.toJson()),
      );
      expect(
        after.refunds.map((p) => p.toJson()),
        historyBefore.refunds.map((p) => p.toJson()),
      );
      expect(find.text('عضو بعد التصحيح'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

class Fixture {
  Fixture(this.db, this.auth, this.owner, this.repo, this.id, this.path);
  final AppDatabase db;
  final LocalAuthService auth;
  final LocalStaffSession owner;
  final GymRepository repo;
  final String id;
  final String? path;
  bool closed = false;
  static Future<Fixture> create({bool fileBacked = false}) async {
    final path = fileBacked
        ? '${Directory.systemTemp.createTempSync('logic-fit-correction-').path}/test.sqlite'
        : null;
    final db = AppDatabase.forTesting(
      path == null ? NativeDatabase.memory() : NativeDatabase(File(path)),
    );
    await db.seedApprovedPlans();
    final auth = LocalAuthService(db, iterations: 10);
    final owner = await auth.createFirstOwner(
      username: 'member.acceptance',
      displayName: 'اختبار الواجهة',
      password: 'isolated-member-passphrase',
    );
    final repo = GymRepository(db);
    final now = DateTime.now().toUtc();
    final day = BusinessClock().cairoDate(now);
    final id = await repo.createMember(
      actor: owner.id,
      memberCode: 'TEST-0001',
      name: 'أحمد محمد — اختبار معزول',
      phone: '01012345678',
      notes: 'بيانات اختبار فقط',
      createdAt: now,
    );
    await repo.createSubscription(
      memberId: id,
      planCode: 'gym_only',
      membershipTypeCode: 'monthly',
      actor: owner.id,
      startDate: day,
      now: now,
      advancePaymentMinor: 10000,
      paymentMethod: PaymentMethod.cash,
    );
    final details = await repo.getMemberDetails(memberId: id, actor: owner.id);
    await repo.refund(
      paymentId: details.payments.single.id,
      actor: owner.id,
      amountMinor: 2000,
      method: PaymentMethod.cash,
      reason: 'اختبار رد',
      refundedAt: now,
      authorized: true,
    );
    return Fixture(db, auth, owner, repo, id, path);
  }

  Future<MemberDetails> details() =>
      repo.getMemberDetails(memberId: id, actor: owner.id);
  Future<void> close() async {
    if (!closed) await db.close();
  }
}
