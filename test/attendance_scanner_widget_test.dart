import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/app_root.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:top_gym_app/domain/business_clock.dart';

class _AttendanceTestClock extends BusinessClock {
  DateTime instant = DateTime.utc(2026, 11, 25, 10, 17);
  @override
  DateTime nowUtc() => instant;
}

void main() => registerAttendanceTests();
void registerAttendanceTests({bool native = false}) {
  testWidgets(
    'USB QR lookup shows a card and requires an explicit attendance action',
    (tester) async {
      final clock = _AttendanceTestClock();
      Future<void> capture(String name) async {
        Scrollable.of(
          tester.element(find.text('زيارات اليوم').last),
        ).position.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('attendance-screenshot-root')),
          );
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory(
            'dist/.staging/shell-1.0.32-evidence/${native ? 'windows' : 'widgets'}',
          );
          await dir.create(recursive: true);
          await File(
            '${dir.path}/$name.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      const cameraChannel = MethodChannel('plugins.flutter.io/camera');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        cameraChannel,
        (call) async => call.method == 'availableCameras' ? <dynamic>[] : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          cameraChannel,
          null,
        ),
      );
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
      final previousErrorHandler = FlutterError.onError;
      String? renderDiagnostics;
      FlutterError.onError = (details) {
        if (details.exception is FlutterError) {
          renderDiagnostics = <String>[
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
      final auth = LocalAuthService(database, iterations: 1000);
      final owner = await auth.createFirstOwner(
        username: 'scanner.owner',
        displayName: 'Scanner Owner',
        password: 'scanner-owner-passphrase',
      );
      // Keep the golden independent of the machine's current calendar date.
      final testNow = DateTime.utc(2026, 11, 24, 12);
      final created = await GymRepository(database).registerMember(
        actor: owner.id,
        name: 'USB Scanner Member',
        phone: '01000000991',
        registrationDate: testNow,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: testNow,
        now: testNow,
      );
      final other = await GymRepository(database).registerMember(
        actor: owner.id,
        name: 'USB Scanner Another Member',
        phone: '01000000992',
        registrationDate: testNow,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: testNow,
        now: testNow,
      );
      final member = await (database.select(
        database.members,
      )..where((row) => row.id.equals(created.memberId))).getSingle();
      await (database.update(
        database.members,
      )..where((row) => row.id.equals(member.id))).write(
        const MembersCompanion(qrToken: Value('stable-test-token-001')),
      );
      const payload = 'TOPGYM:stable-test-token-001';

      final cairoFont = FontLoader('Cairo')
        ..addFont(rootBundle.load('assets/fonts/Cairo-Variable.ttf'));
      await cairoFont.load();
      final materialIconsFont = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await materialIconsFont.load();

      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('attendance-screenshot-root'),
          child: ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWith((ref) => database),
              localAuthServiceProvider.overrideWith((ref) => auth),
              businessClockProvider.overrideWithValue(clock),
            ],
            child: const TopGymApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final loginFields = find.byType(TextFormField);
      await tester.enterText(loginFields.at(0), 'scanner.owner');
      await tester.enterText(loginFields.at(1), 'scanner-owner-passphrase');
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      final branchContinue = find.byKey(
        const ValueKey('login-branch-continue'),
      );
      if (branchContinue.evaluate().isNotEmpty) {
        await tester.tap(branchContinue);
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byKey(const ValueKey('workspace-tab-attendance')));
      await tester.pumpAndSettle();
      final scanner = find.byKey(const ValueKey('attendance-member-lookup'));
      expect(scanner, findsOneWidget);
      expect(
        tester.widget<TextField>(scanner).focusNode?.hasFocus,
        isTrue,
        reason: 'USB barcode scanners send their contents as keyboard input.',
      );
      expect(
        find.byKey(const ValueKey('attendance-usb-scanner-status')),
        findsOneWidget,
      );
      for (final size in [
        const Size(1920, 1080),
        const Size(1366, 768),
        const Size(1024, 600),
        const Size(600, 800),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Attendance screen must fit at $size. $renderDiagnostics',
        );
        expect(scanner, findsOneWidget);
      }
      tester.view.physicalSize = const Size(1600, 1000);
      await tester.pumpAndSettle();

      await tester.enterText(scanner, 'USB');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(scanner, 'USB Scanner');
      await tester.pump(const Duration(milliseconds: 499));
      // Fake-clock widget tests verify the exact boundary. Native frames use
      // wall time and can legitimately cross 500ms while rasterizing.
      if (!native) {
        expect(
          find.byKey(const ValueKey('attendance-search-results')),
          findsNothing,
        );
      }
      expect(find.textContaining('ثانيتين'), findsNothing);
      expect(find.textContaining('1000ms'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('attendance-result-card-${member.id}')),
        findsOneWidget,
        reason:
            'Manual search runs after 500 milliseconds and cancels older input.',
      );
      expect(
        find.byKey(ValueKey('attendance-result-card-${other.memberId}')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(ValueKey('attendance-result-card-${member.id}')),
      );
      await tester.tap(
        find.byKey(ValueKey('attendance-result-card-${member.id}')),
      );
      await tester.pumpAndSettle();
      expect(await database.select(database.attendanceVisits).get(), isEmpty);
      await tester.tap(find.byTooltip('مسح البحث'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('attendance-scanner-activate')),
      );
      // The card opens the camera directly; no USB chooser is required.
      final cardTap = tester
          .widget<InkWell>(find.byKey(const ValueKey('attendance-camera-card')))
          .onTap!;
      await tester.tapAt(
        tester
                .getRect(find.byKey(const ValueKey('attendance-camera-card')))
                .topCenter +
            const Offset(0, 24),
      );
      cardTap(); // rapid duplicate activation must not stack dialogs
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('attendance-usb-input')), findsNothing);
      expect(
        find.byKey(const ValueKey('attendance-camera-dialog')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('attendance-camera-reader')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('attendance-camera-status')),
        findsOneWidget,
      );
      if (native) {
        await tester.pump(const Duration(seconds: 2));
        await capture('camera-availability');
      }
      // No-camera/error states keep the USB route available.
      await tester.tap(
        find.byKey(const ValueKey('attendance-camera-usb-fallback')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('attendance-camera-dialog')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('attendance-usb-input')),
        findsOneWidget,
      );
      // Exercise the fallback USB route, including Enter and repeated frames.
      await tester.enterText(
        find.byKey(const ValueKey('attendance-usb-input')),
        payload,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('attendance-result-card-${member.id}')),
        findsOneWidget,
      );
      expect(await database.select(database.attendanceVisits).get(), isEmpty);
      await tester.tap(find.byTooltip('مسح البحث'));
      await tester.pumpAndSettle();

      Future<void> scan() async {
        await tester.enterText(scanner, payload);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        final layoutError = tester.takeException();
        expect(layoutError, isNull, reason: renderDiagnostics);
      }

      await tester.enterText(scanner, 'TOPGYM:unknown-reader-code');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('رمز QR غير معروف'), findsOneWidget);
      expect(await database.select(database.attendanceVisits).get(), isEmpty);
      await tester.tap(find.byTooltip('مسح البحث'));
      await tester.pumpAndSettle();

      await scan();
      expect(
        find.byKey(ValueKey('attendance-result-card-${member.id}')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('attendance-recognized-name')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('attendance-recognized-identity')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('attendance-recognized-status')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('attendance-recognized-plan')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('attendance-recognized-type')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('attendance-recognized-date-range')),
        findsOneWidget,
      );
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      final scannerRect = tester.getRect(
        find.byKey(const ValueKey('attendance-usb-scanner-status')),
      );
      final resultRect = tester.getRect(
        find.byKey(ValueKey('attendance-result-card-${member.id}')),
      );
      final memberRect = tester.getRect(
        find.byKey(const ValueKey('attendance-member-recognized-card')),
      );
      expect(scannerRect.left, lessThan(resultRect.left));
      expect(memberRect.left, greaterThan(scannerRect.left));
      await capture('attendance-1366x768');
      if (!native) {
        await expectLater(
          find.byKey(const ValueKey('attendance-screenshot-root')),
          matchesGoldenFile('goldens/attendance-1366x768.png'),
        );
      }
      for (final size in [const Size(1024, 600), const Size(600, 800)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Screenshot at $size');
        final label = '${size.width.toInt()}x${size.height.toInt()}';
        await capture('attendance-$label');
        if (!native) {
          await expectLater(
            find.byKey(const ValueKey('attendance-screenshot-root')),
            matchesGoldenFile('goldens/attendance-$label.png'),
          );
        }
      }
      tester.view.physicalSize = const Size(1600, 1000);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey('attendance-result-card-${member.id}')),
      );
      await tester.pumpAndSettle();
      var visits = await database.select(database.attendanceVisits).get();
      expect(visits, isEmpty, reason: 'Scanning only looks up the member.');
      await tester.ensureVisible(
        find.byKey(ValueKey('attendance-action-${member.id}')),
      );
      await tester.tap(find.byKey(ValueKey('attendance-action-${member.id}')));
      await tester.pumpAndSettle();
      expect(find.textContaining('تم تسجيل حضور'), findsOneWidget);
      visits = await database.select(database.attendanceVisits).get();
      expect(visits, hasLength(1));
      for (final size in [
        const Size(1366, 768),
        const Size(1024, 768),
        const Size(600, 800),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await capture('final-${size.width.toInt()}-light');
        expect(tester.takeException(), isNull);
      }
      tester.view.physicalSize = const Size(1366, 768);
      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await tester.pumpAndSettle();
      await capture('final-1366-dark');
      expect(tester.takeException(), isNull);
      expect(visits.single.checkOutAt, isNull);
      expect(visits.single.checkInAt.toUtc(), clock.instant);
      expect(
        find.text('12:17'),
        findsOneWidget,
        reason: 'Cairo display must retain the stored hour and minute.',
      );
      expect(
        find.byKey(const ValueKey('attendance-history-table-header')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('attendance-history-row-${visits.single.id}')),
        findsOneWidget,
      );
      for (final size in [
        const Size(1366, 768),
        const Size(1024, 600),
        const Size(600, 800),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'History table at $size',
        );
      }
      tester.view.physicalSize = const Size(1600, 1000);
      await tester.pumpAndSettle();

      clock.instant = clock.instant.add(const Duration(minutes: 23));
      await scan();
      await tester.tap(
        find.byKey(ValueKey('attendance-result-card-${member.id}')),
      );
      await tester.pumpAndSettle();
      expect(find.text('تسجيل انصراف'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(ValueKey('attendance-action-${member.id}')),
      );
      await tester.tap(find.byKey(ValueKey('attendance-action-${member.id}')));
      await tester.pumpAndSettle();
      visits = await database.select(database.attendanceVisits).get();
      expect(visits, hasLength(1));
      expect(visits.single.checkOutAt, isNotNull);
      expect(visits.single.checkoutType, 'manual');
      expect(
        visits.single.checkOutAt!.difference(visits.single.checkInAt),
        const Duration(minutes: 23),
      );
      expect(find.textContaining('12:40'), findsOneWidget);
      await capture('attendance-times-verified');

      await scan();
      await tester.tap(
        find.byKey(ValueKey('attendance-result-card-${member.id}')),
      );
      await tester.pumpAndSettle();
      expect(find.text('تمت الزيارة اليوم'), findsOneWidget);
      final repeatedAttendanceAction = tester.widget<FilledButton>(
        find.byKey(ValueKey('attendance-action-${member.id}')),
      );
      expect(repeatedAttendanceAction.onPressed, isNull);
      visits = await database.select(database.attendanceVisits).get();
      expect(visits, hasLength(1));
    },
  );
}
