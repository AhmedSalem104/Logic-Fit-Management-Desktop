import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Windows tables paginate five isolated test members', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 768);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final auth = LocalAuthService(db, iterations: 1000);
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => db),
        localAuthServiceProvider.overrideWith((ref) => auth),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
    });
    final output = Directory('build/ui-evidence/pagination-20261122')
      ..createSync(recursive: true);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const RepaintBoundary(
          key: ValueKey('pagination-capture'),
          child: TopGymApp(),
        ),
      ),
    );
    await container.read(databaseInitializationProvider.future);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'owner.page.test');
    await tester.enterText(fields.at(1), 'Test Owner');
    await tester.enterText(fields.at(2), 'only-for-pagination-test');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    final owner = (await db.select(db.localStaffAccounts).get()).single;
    for (var i = 1; i <= 7; i++) {
      await GymRepository(db).createMember(
        actor: owner.id,
        memberCode: 'PAGE-TEST-$i',
        name: 'Test Member $i',
        phone: '0100000000$i',
      );
    }
    await tester.tap(find.byTooltip('تحديث البيانات'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('workspace-tab-members')));
    await tester.pumpAndSettle();
    expect(tester.widget<DataTable>(find.byType(DataTable)).rows, hasLength(5));
    expect(find.text('1 / 2'), findsOneWidget);
    expect(
      tester.getRect(find.byType(DataTable)).bottom,
      lessThanOrEqualTo(
        tester
                .getRect(find.byKey(const ValueKey('members-table-surface')))
                .bottom -
            55,
      ),
      reason: 'all five rows are visible above pagination at 1366x768',
    );

    Future<void> capture(String name) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('pagination-capture')),
      );
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File(
        '${output.path}/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    }

    await capture('members-page-1-1366x768');
    await tester.tap(find.byTooltip('التالي'));
    await tester.pumpAndSettle();
    expect(tester.widget<DataTable>(find.byType(DataTable)).rows, hasLength(2));
    expect(find.text('2 / 2'), findsOneWidget);
    await capture('members-page-2-1366x768');
    tester.view.physicalSize = const Size(720, 500);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'compact member table');
    await capture('members-page-2-720x500');
  });
}
