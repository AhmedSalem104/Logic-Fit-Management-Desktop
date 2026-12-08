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
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/calendar_rules.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('dashboard layouts render without overflow and capture states', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1920, 1080);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.seedApprovedPlans();
    final auth = LocalAuthService(database, iterations: 1000);
    final owner = await auth.createFirstOwner(
      username: 'visual.owner',
      displayName: 'مالك اختبار بصري',
      password: 'visual-test-owner-passphrase',
    );
    final clock = BusinessClock();
    final now = clock.nowUtc();
    final today = dateOnly(clock.cairoDate(now));
    final repository = GymRepository(database);
    final syntheticMember = await repository.registerMember(
      actor: owner.id,
      name: 'عضو اختبار لوحة التحكم',
      phone: '01000000999',
      registrationDate: today,
      planCode: 'gym_only',
      membershipTypeCode: 'monthly',
      startDate: DateTime(today.year, today.month, 1),
      now: now,
      initialPaymentMinor: 35000,
      paymentMethod: PaymentMethod.cash,
      collectedAt: now,
    );
    await repository.checkIn(
      memberId: syntheticMember.memberId,
      instant: now,
      businessDate: today,
      actor: owner.id,
      authorizedOverride: false,
    );
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => database),
        themeModeProvider.overrideWith(_LightThemeModeController.new),
        localAuthServiceProvider.overrideWith(
          (ref) => LocalAuthService(database, iterations: 1000),
        ),
      ],
    );
    final captureRoot = GlobalKey();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await database.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(key: captureRoot, child: const TopGymApp()),
      ),
    );
    await tester.pumpAndSettle();
    final loginFields = find.byType(TextFormField);
    await tester.enterText(loginFields.at(0), 'visual.owner');
    await tester.enterText(loginFields.at(1), 'visual-test-owner-passphrase');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    final output = Directory(
      'build/ui-evidence/dashboard-${DateTime.now().toIso8601String().replaceAll(':', '-')}',
    )..createSync(recursive: true);
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Dashboard layout: $name');
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(captureRoot),
      );
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File(
        '${output.path}${Platform.pathSeparator}$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    }

    for (final size in [const Size(1366, 768), const Size(1920, 1080)]) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('primary-sidebar')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dashboard-primary-occupancy')),
        findsOneWidget,
      );
      await capture('$label-expanded-light');

      await tester.tap(find.byKey(const ValueKey('sidebar-collapse-toggle')));
      await tester.pumpAndSettle();
      await capture('$label-collapsed-light');

      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await tester.pumpAndSettle();
      await capture('$label-collapsed-dark');

      await tester.tap(find.byKey(const ValueKey('sidebar-collapse-toggle')));
      await tester.pumpAndSettle();
      await capture('$label-expanded-dark');

      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await tester.pumpAndSettle();
    }

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Dashboard at 1024x768');
    expect(
      output.listSync().whereType<File>().length,
      8,
      reason: 'Capture expanded/collapsed sidebar in light/dark at two sizes.',
    );
  });
}

class _LightThemeModeController extends ThemeModeController {
  @override
  ThemeMode build() => ThemeMode.light;
}
