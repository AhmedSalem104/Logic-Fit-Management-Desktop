import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  testWidgets('expired attendance requires an authorized predefined reason', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    final previousErrorHandler = FlutterError.onError;
    String? layoutDiagnostic;
    FlutterError.onError = (details) {
      if (details.exception is FlutterError) {
        layoutDiagnostic = <String>[
          details.exceptionAsString(),
          ...?details.informationCollector?.call().map(
            (node) => node.toString(),
          ),
        ].join('\n');
      }
      previousErrorHandler?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousErrorHandler);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'owner.override',
          displayName: 'Override Owner',
          password: 'override-test-passphrase',
        );
    final now = DateTime.now().toUtc();
    final clock = BusinessClock();
    final expiredStart = clock.cairoDate(
      now.subtract(const Duration(days: 90)),
    );
    final registration = await GymRepository(database).registerMember(
      actor: owner.id,
      name: 'Expired UI Member',
      phone: '01000000123',
      registrationDate: expiredStart,
      planCode: 'gym_only',
      membershipTypeCode: 'monthly',
      startDate: expiredStart,
      now: now.subtract(const Duration(days: 90)),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) => database),
          localAuthServiceProvider.overrideWith(
            (ref) => LocalAuthService(database, iterations: 1000),
          ),
        ],
        child: const TopGymApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Owner setup screen should fit.',
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'owner.override');
    await tester.enterText(fields.at(1), 'override-test-passphrase');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    final branchContinue = find.byKey(const ValueKey('login-branch-continue'));
    if (branchContinue.evaluate().isNotEmpty) {
      await tester.tap(branchContinue);
      await tester.pumpAndSettle();
    }
    expect(
      tester.takeException(),
      isNull,
      reason: 'Workspace should fit after login.',
    );
    expect(find.byKey(const ValueKey('primary-sidebar')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('workspace-tab-attendance')));
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Attendance workspace should fit.',
    );
    tester.view.physicalSize = const Size(1024, 600);
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Attendance screen at 1024x600. $layoutDiagnostic',
    );
    tester.view.physicalSize = const Size(1600, 1000);
    await tester.pumpAndSettle();

    final lookup = find.byKey(const ValueKey('attendance-member-lookup'));
    await tester.enterText(lookup, registration.memberCode);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Member lookup should fit.');
    final attendanceAction = find.byKey(
      ValueKey('attendance-action-${registration.memberId}'),
    );
    await tester.ensureVisible(attendanceAction);
    await tester.tap(attendanceAction);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    for (final size in [const Size(1024, 600), const Size(720, 500)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Override dialog at $size. $layoutDiagnostic',
      );
    }
    tester.view.physicalSize = const Size(1600, 1000);
    await tester.pumpAndSettle();
    final approve = tester.widget<FilledButton>(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    expect(approve.onPressed, isNull);

    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .byWidgetPredicate(
            (widget) =>
                widget is DropdownMenuItem<String> &&
                widget.value == 'expired_membership',
          )
          .last,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pumpAndSettle();

    final visit =
        (await (database.select(database.attendanceVisits)
                  ..where((row) => row.memberId.equals(registration.memberId)))
                .get())
            .single;
    expect(visit.overrideReasonCode, 'expired_membership');
    expect(visit.staffId, owner.id);
  });
}
