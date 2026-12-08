import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/app/widgets/top_gym_notification.dart';

void main() {
  testWidgets('notification survives the originating content being disposed', (
    tester,
  ) async {
    final visible = ValueNotifier(true);
    late BuildContext target;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (context, value, _) => value
                ? Builder(
                    builder: (c) {
                      target = c;
                      return const Text('source');
                    },
                  )
                : const Text('replacement'),
          ),
        ),
      ),
    );
    TopGymNotification.show(target, 'Saved');
    visible.value = false;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    visible.dispose();
  });
  for (final brightness in Brightness.values) {
    testWidgets(
      'notifications use top-left placement and semantic styles in $brightness',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        late BuildContext target;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTopGymTheme(brightness),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Builder(
                  builder: (context) {
                    target = context;
                    return const SizedBox();
                  },
                ),
              ),
            ),
          ),
        );

        final cases = <(TopGymNotificationType, IconData, String)>[
          (
            TopGymNotificationType.success,
            Icons.check_circle_outline_rounded,
            'نجاح',
          ),
          (TopGymNotificationType.error, Icons.error_outline_rounded, 'خطأ'),
          (
            TopGymNotificationType.warning,
            Icons.warning_amber_rounded,
            'تنبيه',
          ),
          (TopGymNotificationType.info, Icons.info_outline_rounded, 'معلومة'),
        ];
        final colors = <Color>{};
        for (final (type, icon, label) in cases) {
          TopGymNotification.show(target, 'رسالة اختبار', type: type);
          await tester.pumpAndSettle();
          final notification = find.byKey(
            const ValueKey('top-gym-notification'),
          );
          expect(notification, findsOneWidget);
          expect(tester.getTopLeft(notification), const Offset(16, 16));
          expect(tester.getSize(notification).width, 400);
          expect(find.text(label), findsOneWidget);
          expect(find.byIcon(icon), findsOneWidget);
          colors.add(tester.widget<Icon>(find.byIcon(icon)).color!);
          expect(find.byType(SnackBar), findsNothing);
        }
        expect(colors, hasLength(4));
        await tester.tap(find.byTooltip('إغلاق الإشعار'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('top-gym-notification')),
          findsNothing,
        );
      },
    );
  }

  testWidgets(
    'notification appears above a dialog and expires without blocking input',
    (tester) async {
      late BuildContext target;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                target = context;
                return TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const AlertDialog(title: Text('Dialog')),
                  ),
                  child: const Text('Open'),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      TopGymNotification.show(
        target,
        'Saved',
        type: TopGymNotificationType.success,
      );
      await tester.pumpAndSettle();
      expect(find.text('Dialog'), findsOneWidget);
      expect(find.text('Saved'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsNothing);
      expect(find.text('Dialog'), findsOneWidget);
    },
  );

  testWidgets('long messages remain scrollable in a narrow window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late BuildContext target;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              target = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    TopGymNotification.show(
      target,
      'رسالة طويلة ' * 80,
      type: TopGymNotificationType.error,
    );
    await tester.pumpAndSettle();
    final rect = tester.getRect(
      find.byKey(const ValueKey('top-gym-notification')),
    );
    expect(rect.left, 16);
    expect(rect.right, lessThanOrEqualTo(320));
    expect(rect.bottom, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('إغلاق الإشعار'));
    await tester.pumpAndSettle();
  });
}
