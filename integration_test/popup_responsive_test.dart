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
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Windows popup layouts use an isolated database', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 768);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => database),
        localAuthServiceProvider.overrideWith(
          (ref) => LocalAuthService(database, iterations: 1000),
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await database.close();
    });
    final output = Directory('build/ui-evidence/popups-20261122')
      ..createSync(recursive: true);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const RepaintBoundary(
          key: ValueKey('popup-capture'),
          child: TopGymApp(),
        ),
      ),
    );
    await container.read(databaseInitializationProvider.future);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'owner.popup.test');
    await tester.enterText(fields.at(1), 'Popup Test Owner');
    await tester.enterText(fields.at(2), 'popup-test-only-password');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    Future<void> capture(String name, Size size) async {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$name at $size');
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('popup-capture')),
      );
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File(
        '${output.path}/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    }

    await tester.tap(find.byKey(const ValueKey('workspace-tab-members')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('members-add-button')));
    await tester.pumpAndSettle();
    await capture('member-add-1366x768', const Size(1366, 768));
    await capture('member-add-720x500', const Size(720, 500));
    tester.view.physicalSize = const Size(1366, 768);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إغلاق').last);
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('workspace-tab-membership-types')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('membership-types-add-button')));
    await tester.pumpAndSettle();
    await capture('membership-type-1366x768', const Size(1366, 768));
    await capture('membership-type-720x500', const Size(720, 500));
    tester.view.physicalSize = const Size(1366, 768);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إغلاق').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('تبديل المظهر'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('membership-types-add-button')));
    await tester.pumpAndSettle();
    await capture('membership-type-light-720x500', const Size(720, 500));
    tester.view.physicalSize = const Size(1366, 768);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إغلاق').last);
    await tester.pumpAndSettle();
  });
}
