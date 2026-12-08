import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/catalog_screens.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'test_fonts.dart';

void main() {
  setUpAll(loadTopGymTestFonts);

  testWidgets('catalog screens render at desktop, compact, and narrow widths', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedApprovedPlans();
    final owner = await LocalAuthService(database, iterations: 1000)
        .createFirstOwner(
          username: 'catalog.visual.owner',
          displayName: 'Visual QA',
          password: 'catalog-visual-qa-password',
        );

    for (final scenario in [
      (
        name: 'packages',
        page: PackagesManagementScreen(
          actorId: owner.id,
          canManage: true,
          permissions: owner.permissionCodes,
        ),
      ),
      (
        name: 'prices',
        page: PricingManagementScreen(
          actorId: owner.id,
          canManage: true,
          permissions: owner.permissionCodes,
        ),
      ),
      (
        name: 'membership-types',
        page: MembershipTypesManagementScreen(
          actorId: owner.id,
          canManage: true,
          permissions: owner.permissionCodes,
        ),
      ),
    ]) {
      for (final size in [
        const Size(1366, 768),
        const Size(1024, 768),
        const Size(600, 768),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWith((ref) => database)],
            child: MaterialApp(
              theme: buildTopGymTheme(Brightness.light),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(body: scenario.page),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${scenario.name} at $size',
        );
        final sizeLabel = '${size.width.toInt()}x${size.height.toInt()}';
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile('goldens/catalog-${scenario.name}-$sizeLabel.png'),
        );
      }
    }
  });
}
