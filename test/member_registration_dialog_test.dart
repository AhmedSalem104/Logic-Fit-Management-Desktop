import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/member_registration_dialog.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  testWidgets(
    'member registration validates, rolls back atomically and retains draft on failure',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.seedApprovedPlans();
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'owner.registration-ui',
        displayName: 'Registration Owner',
        password: 'registration-test-passphrase',
      );
      final repository = GymRepository(db);
      final package = (await repository.listPackages()).first;
      final type = (await repository.listMembershipTypes()).first;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () => showMemberRegistrationDialog(
                      context,
                      repository: repository,
                      actorId: owner.id,
                      canManageFinance: true,
                      permissions: owner.permissionCodes,
                      clock: BusinessClock(),
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('بيانات العضو'), findsOneWidget);
      expect(find.text('الاشتراك'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('التفاصيل المالية'),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('التفاصيل المالية'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('الاسم الكامل *'),
        -280,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('member-registration-status')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('member-registration-photo')),
        findsOneWidget,
      );

      const unconditionalTargets = [
        'member.registration.photo',
        'member.registration.section',
        'member.registration.name',
        'member.registration.code',
        'member.registration.phone',
        'member.registration.registrationDate',
        'member.registration.notes',
        'member.registration.package',
        'member.registration.type',
        'member.registration.startDate',
        'member.registration.endDate',
        'member.registration.status',
        'member.registration.basePrice',
        'member.registration.discountType',
        'member.registration.discountValue',
        'member.registration.finalPrice',
        'member.registration.initialPayment',
        'member.registration.balance',
        'member.registration.save',
      ];
      for (final id in unconditionalTargets) {
        final target = GuideTargetRegistry.instance.find(
          id,
          AppRouteId.members,
        );
        expect(target, isNotNull, reason: 'Missing member target $id');
        expect(target!.explanationAr, isNotEmpty, reason: 'Missing Arabic $id');
        expect(target.explanationEn, isNotEmpty, reason: 'Missing English $id');
      }

      final packageGuideTarget = find.byKey(
        const ValueKey('guide-target-member.registration.package'),
      );
      await tester.ensureVisible(packageGuideTarget);
      await tester.pumpAndSettle();
      final packageNameOccurrencesBefore = find
          .text(package.nameAr)
          .evaluate()
          .length;
      GuideTargetRegistry.instance.setExplainMode(true);
      await tester.pump();
      await tester.tap(packageGuideTarget);
      await tester.pump();
      expect(GuideTargetRegistry.instance.explainMode, isFalse);
      expect(
        GuideTargetRegistry.instance.takePendingExplanation()?.id,
        'member.registration.package',
      );
      expect(
        find.text(package.nameAr).evaluate().length,
        packageNameOccurrencesBefore,
        reason: 'Explain Mode must not open the package selector.',
      );

      final initialPayment = find.byKey(
        const ValueKey('member-registration-initial-payment'),
      );
      await tester.scrollUntilVisible(
        initialPayment,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(initialPayment, '50');
      await tester.pump();
      for (final id in [
        'member.registration.paymentMethod',
        'member.registration.collectionDate',
      ]) {
        final target = GuideTargetRegistry.instance.find(
          id,
          AppRouteId.members,
        );
        expect(target, isNotNull, reason: 'Missing conditional target $id');
        expect(target!.explanationAr, isNotEmpty, reason: 'Missing Arabic $id');
        expect(target.explanationEn, isNotEmpty, reason: 'Missing English $id');
      }
      await tester.enterText(initialPayment, '0');
      await tester.pump();

      final textFields = find.byType(TextFormField);
      expect(textFields, findsWidgets);
      await tester.enterText(textFields.at(0), 'UI Test Member');
      await tester.enterText(textFields.at(2), '01012345678');

      final planDropdown = find.byKey(
        const ValueKey('member-registration-package'),
      );
      await tester.scrollUntilVisible(
        planDropdown,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tapAt(_visibleRightCenter(tester, planDropdown));
      await tester.pumpAndSettle();
      await tester.tap(find.text(package.nameAr).last);
      await tester.pumpAndSettle();

      final typeDropdown = find.byKey(
        const ValueKey('member-registration-type'),
      );
      await tester.scrollUntilVisible(
        typeDropdown,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tapAt(_visibleRightCenter(tester, typeDropdown));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(type.nameAr).last);
      await tester.pumpAndSettle();

      await db.customStatement('''
        CREATE TRIGGER fail_subscription_insert
        BEFORE INSERT ON subscriptions
        BEGIN SELECT RAISE(ABORT, 'injected test failure'); END
      ''');
      final saveMemberButton = find.byKey(
        const ValueKey('guide-target-member.registration.save'),
      );
      await tester.ensureVisible(saveMemberButton);
      await tester.pumpAndSettle();
      await tester.tapAt(_visibleRightCenter(tester, saveMemberButton));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(await db.select(db.members).get(), isEmpty);
      expect(await db.select(db.subscriptions).get(), isEmpty);
      expect(await db.select(db.payments).get(), isEmpty);
      expect(await db.select(db.memberPhotos).get(), isEmpty);
      final nameField = tester.widget<TextFormField>(textFields.at(0));
      expect(nameField.controller!.text, 'UI Test Member');

      await db.customStatement('DROP TRIGGER fail_subscription_insert');
      await tester.ensureVisible(saveMemberButton);
      await tester.pumpAndSettle();
      await tester.tapAt(_visibleRightCenter(tester, saveMemberButton));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect((await db.select(db.members).get()).single.name, 'UI Test Member');
      expect(await db.select(db.subscriptions).get(), hasLength(1));
      expect(await db.select(db.payments).get(), isEmpty);
      expect(await db.select(db.memberPhotos).get(), isEmpty);
      expect(
        (await db.select(db.auditLogs).get()).where(
          (row) => row.action != 'auth.bootstrap',
        ),
        hasLength(2),
      );
      expect(await db.select(db.syncOutbox).get(), hasLength(2));

      tester.view.physicalSize = const Size(540, 700);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      final submit = find.byIcon(Icons.person_add_alt_1_rounded).last;
      expect(tester.getRect(submit).bottom, lessThanOrEqualTo(700));
      expect(tester.takeException(), isNull);
    },
  );
}

Offset _visibleRightCenter(WidgetTester tester, Finder finder) {
  final bounds = tester.getRect(finder);
  final point = Offset(bounds.right - 12, bounds.center.dy);
  expect(tester.getRect(finder).contains(point), isTrue);
  return point;
}
