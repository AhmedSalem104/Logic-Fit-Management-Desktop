import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/widgets/top_workspace_tabs.dart';

void main() {
  const destinations = [
    TopWorkspaceDestination(
      id: 'dashboard',
      label: 'لوحة التحكم',
      icon: Icons.dashboard,
      identityColor: Color(0xFFE59500),
    ),
    TopWorkspaceDestination(
      id: 'members',
      label: 'المشتركين',
      icon: Icons.groups,
      identityColor: Color(0xFF22C3A6),
    ),
    TopWorkspaceDestination(
      id: 'attendance',
      label: 'الحضور والانصراف',
      icon: Icons.qr_code_scanner,
      identityColor: Color(0xFF4F9CF9),
    ),
    TopWorkspaceDestination(
      id: 'packages',
      label: 'الباقات والأسعار',
      icon: Icons.inventory,
      identityColor: Color(0xFFA78BFA),
    ),
    TopWorkspaceDestination(
      id: 'membership-types',
      label: 'أنواع العضويات',
      icon: Icons.calendar_month,
      identityColor: Color(0xFFF28B54),
    ),
  ];

  for (final brightness in Brightness.values) {
    testWidgets('single-row navigation and overflow work in $brightness', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var selected = 0;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topCenter,
                  child: TopWorkspaceTabs(
                    destinations: destinations,
                    selectedIndex: selected,
                    onSelected: (value) => setState(() => selected = value),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final destination in destinations) {
        expect(
          find.byKey(ValueKey('workspace-tab-${destination.id}')),
          findsOneWidget,
        );
      }
      final selectedSurface = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('workspace-surface-dashboard')),
      );
      expect(
        (selectedSurface.decoration! as BoxDecoration).gradient,
        isNotNull,
      );
      expect(find.byKey(const ValueKey('workspace-more')), findsNothing);
      tester.view.physicalSize = const Size(380, 700);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('workspace-more')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('workspace-more')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('workspace-overflow-membership-types')),
      );
      await tester.pumpAndSettle();
      expect(selected, 4);
      expect(tester.takeException(), isNull);
    });
  }
}
