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
import 'package:top_gym_app/app/widgets/top_gym_notification.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('membership types desktop layout uses isolated data', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 768);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => db),
        localAuthServiceProvider.overrideWith(
          (ref) => LocalAuthService(db, iterations: 1000),
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
    });
    final evidence = Directory('build/ui-evidence/navigation-headers-20261122')
      ..createSync(recursive: true);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const RepaintBoundary(
          key: ValueKey('ui-capture'),
          child: TopGymApp(),
        ),
      ),
    );
    await container.read(databaseInitializationProvider.future);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'owner.ui.test');
    await tester.enterText(fields.at(1), 'Test Owner');
    await tester.enterText(fields.at(2), 'test-only-long-passphrase');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    final owner = (await db.select(db.localStaffAccounts).get()).single;
    await GymRepository(db).createMember(
      actor: owner.id,
      memberCode: 'TG-HEADER-TEST',
      name: 'Synthetic Header Member',
      phone: '01000009001',
    );
    container.invalidate(dashboardSummaryProvider);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('تحديث البيانات'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('header-sync-status')));
    await tester.pumpAndSettle();
    expect(find.text('عمليات معلقة: 1'), findsOneWidget);
    await tester.tap(find.text('إغلاق'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('workspace-tab-membership-types')),
    );
    await tester.pumpAndSettle();
    final currentBrightness = Theme.of(
      tester.element(find.byKey(const ValueKey('page-title-membership-types'))),
    ).brightness;
    if (currentBrightness == Brightness.dark) {
      container
          .read(themeModeProvider.notifier)
          .toggle(effectiveBrightness: currentBrightness);
      await tester.pumpAndSettle();
    }

    for (final (size, name) in [
      (const Size(1920, 1080), 'navigation-1920x1080'),
      (const Size(1366, 768), 'membership-types-1366x768'),
      (const Size(1024, 768), 'membership-types-1024x768'),
      (const Size(680, 600), 'membership-types-compact'),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Layout at $size');
      expect(
        find.byKey(const ValueKey('membership-types-page-size')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('membership-types-status-tabs')),
        findsOneWidget,
      );
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('ui-capture')),
      );
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File(
        '${evidence.path}/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    }
    tester.view.physicalSize = const Size(1366, 768);
    await tester.pumpAndSettle();
    TopGymNotification.show(
      tester.element(find.byKey(const ValueKey('membership-types-search'))),
      'تم حفظ التغييرات محليًا.',
      type: TopGymNotificationType.success,
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('top-gym-notification')), findsOneWidget);
    final notificationBoundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('ui-capture')),
    );
    final notificationImage = await notificationBoundary.toImage(pixelRatio: 1);
    final notificationBytes = await notificationImage.toByteData(
      format: ui.ImageByteFormat.png,
    );
    notificationImage.dispose();
    await File(
      '${evidence.path}/notification-success.png',
    ).writeAsBytes(notificationBytes!.buffer.asUint8List());
    await tester.tap(find.byTooltip('إغلاق الإشعار'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('workspace-tab-members')));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic Header Member'), findsOneWidget);
    final memberBoundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('ui-capture')),
    );
    final memberImage = await memberBoundary.toImage(pixelRatio: 1);
    final memberBytes = await memberImage.toByteData(
      format: ui.ImageByteFormat.png,
    );
    memberImage.dispose();
    await File(
      '${evidence.path}/members-1366x768.png',
    ).writeAsBytes(memberBytes!.buffer.asUint8List());
    container
        .read(themeModeProvider.notifier)
        .toggle(effectiveBrightness: Brightness.light);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Dark theme layout');
    final darkBoundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('ui-capture')),
    );
    final darkImage = await darkBoundary.toImage(pixelRatio: 1);
    final darkBytes = await darkImage.toByteData(
      format: ui.ImageByteFormat.png,
    );
    darkImage.dispose();
    await File(
      '${evidence.path}/members-dark-1366x768.png',
    ).writeAsBytes(darkBytes!.buffer.asUint8List());
  });
}
