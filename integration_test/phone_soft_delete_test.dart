import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:top_gym_app/app/members_screen.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/phone_validation_service.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Windows member phone validation and reversible delete', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    final auth = LocalAuthService(db, iterations: 1000);
    final owner = await auth.createFirstOwner(
      username: 'test.owner',
      displayName: 'Test Owner',
      password: 'isolated-test-password',
    );
    final repo = GymRepository(db);
    final id = await repo.createMember(
      actor: owner.id,
      memberCode: 'UI-TEST-1',
      name: 'First Test Member',
      phone: '01012345678',
    );
    await repo.createMember(
      actor: owner.id,
      memberCode: 'UI-TEST-2',
      name: 'Second Test Member',
      phone: '01133333333',
    );
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => db),
          localAuthServiceProvider.overrideWith((ref) => auth),
        ],
        child: MaterialApp(
          theme: buildTopGymTheme(Brightness.light),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: MembersScreen(
                actorId: owner.id,
                canManageFinance: true,
                permissions: owner.permissionCodes,
                onRefresh: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> openMenu() async {
      final more = find.byKey(Key('member-more-$id'));
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
    }

    await openMenu();
    await tester.tap(find.text('تعديل بيانات العضو'));
    await tester.pumpAndSettle();
    final phone = find.byKey(const Key('member-edit-phone'));
    await tester.enterText(phone, '01012x');
    expect(tester.widget<TextFormField>(phone).controller!.text, '01012345678');
    await tester.enterText(phone, '010123');
    await tester.pumpAndSettle();
    expect(find.text(PhoneValidationService.lengthMessage), findsOneWidget);
    await tester.enterText(phone, '+201133333333');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('member-edit-save')));
    await tester.pumpAndSettle();
    expect(find.text(PhoneValidationService.duplicateMessage), findsOneWidget);
    await tester.ensureVisible(phone);
    await tester.tap(phone);
    await tester.pumpAndSettle();
    await tester.enterText(phone, '01512345678');
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(phone).controller!.text, '01512345678');
    expect(find.text(PhoneValidationService.duplicateMessage), findsNothing);
    await tester.tap(find.byKey(const Key('member-edit-save')));
    await tester.pumpAndSettle();
    expect(
      (await repo.getMemberDetails(memberId: id, actor: owner.id)).member.phone,
      '01512345678',
    );

    await openMenu();
    await tester.tap(find.text('حذف العضو (قابل للاستعادة)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect(find.text('First Test Member'), findsNothing);
    expect(
      (await repo.getMemberDetails(
        memberId: id,
        actor: owner.id,
      )).member.archivedAt,
      isNotNull,
    );
    await tester.tap(find.text('المحذوفون'));
    await tester.pumpAndSettle();
    await openMenu();
    await tester.tap(find.text('استعادة العضو'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect(
      (await repo.getMemberDetails(
        memberId: id,
        actor: owner.id,
      )).member.archivedAt,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}
