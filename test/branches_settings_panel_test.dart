import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/branches/presentation/branches_settings_panel.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late LocalStaffSession owner;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
      username: 'owner.settings',
      displayName: 'Owner',
      password: 'branches-settings-test-pass',
    );
  });

  tearDown(() => db.close());

  testWidgets('owner can create a branch from Settings', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) => db)],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 700,
              child: BranchesSettingsPanel(
                actorId: owner.id,
                isOwner: true,
                activeBranchId: BranchBootstrap.mainId,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('الفروع والأقسام'), findsOneWidget);
    expect(find.text('إضافة فرع'), findsOneWidget);
    expect(find.text('TOP GYM — الفرع الرئيسي'), findsOneWidget);

    await tester.tap(find.text('إضافة فرع'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'EAST');
    await tester.enterText(find.byType(TextFormField).at(1), 'فرع الشرق');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    final created = await (db.select(
      db.branches,
    )..where((row) => row.code.equals('EAST'))).getSingle();
    expect(created.name, 'فرع الشرق');
    expect(
      await (db.select(
        db.branchSections,
      )..where((row) => row.branchId.equals(created.id))).get(),
      hasLength(3),
    );
    expect(
      await (db.select(
        db.auditLogs,
      )..where((row) => row.action.equals('branch.create'))).get(),
      hasLength(1),
    );
  });
}
