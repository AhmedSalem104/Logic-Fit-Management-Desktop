import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/widgets/top_gym_date_range_picker.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';

void main() {
  testWidgets(
    'range picker stays centered, bounded, RTL and supports save/cancel',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      DateTimeRange? result;
      for (final brightness in Brightness.values) {
        for (final size in [
          const Size(1920, 1080),
          const Size(1366, 768),
          const Size(1024, 768),
          const Size(600, 700),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            MaterialApp(
              theme: buildTopGymTheme(brightness),
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: () async {
                        result = await showTopGymDateRangePicker(
                          context: context,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2030),
                          initialDateRange: DateTimeRange(
                            start: DateTime(2026, 11, 1),
                            end: DateTime(2026, 11, 25),
                          ),
                        );
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          final dialog = find.byKey(
            const ValueKey('compact-date-range-dialog'),
          );
          final rect = tester.getRect(dialog);
          expect(rect.width, lessThanOrEqualTo(560));
          expect(rect.height, lessThanOrEqualTo(620));
          expect(rect.center.dx, closeTo(size.width / 2, 1));
          expect(rect.center.dy, closeTo(size.height / 2, 1));
          expect(Directionality.of(tester.element(dialog)), TextDirection.rtl);
          expect(tester.takeException(), isNull);
          final labels = MaterialLocalizations.of(tester.element(dialog));
          await tester.tap(find.text(labels.saveButtonLabel));
          await tester.pumpAndSettle();
          expect(result?.start, DateTime(2026, 11, 1));
          expect(result?.end, DateTime(2026, 11, 25));
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(dialog, findsNothing);
          expect(result, isNull);
        }
      }
    },
  );
}
