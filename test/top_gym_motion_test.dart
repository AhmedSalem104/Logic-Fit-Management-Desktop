import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/theme/top_gym_motion.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/app/widgets/top_gym_notification.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';

void main() {
  testWidgets('local and platform reduced motion resolve to zero duration', (
    tester,
  ) async {
    Duration? resolved;
    await tester.pumpWidget(
      MaterialApp(
        home: TopGymMotionScope(
          reduceMotion: true,
          child: Builder(
            builder: (context) {
              resolved = TopGymMotion.duration(context, TopGymMotion.sidebar);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(resolved, Duration.zero);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              resolved = TopGymMotion.duration(context, TopGymMotion.dialog);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(resolved, Duration.zero);
  });

  testWidgets('route stack preserves mounted page state', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TopGymMotionScope(
          reduceMotion: true,
          child: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: Column(
                children: [
                  TextButton(
                    onPressed: () => setState(() => selected = 1 - selected),
                    child: const Text('Switch'),
                  ),
                  Expanded(
                    child: TopGymMotionStack(
                      index: selected,
                      children: const [
                        _PageCounter(label: 'Page 0'),
                        _PageCounter(label: 'Page 1'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Add Page 0'));
    await tester.pump();
    expect(find.text('Page 0: 1'), findsOneWidget);

    await tester.tap(find.text('Switch'));
    await tester.pump();
    await tester.tap(find.text('Switch'));
    await tester.pump();
    expect(find.text('Page 0: 1'), findsOneWidget);
  });

  testWidgets(
    'fluid route transition renders one surface and interrupts to latest route',
    (tester) async {
      var selected = 0;
      var route = 'route-0';
      await tester.pumpWidget(
        MaterialApp(
          home: TopGymMotionScope(
            reduceMotion: false,
            child: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: Column(
                  children: [
                    Wrap(
                      children: [
                        for (var index = 0; index < 3; index++)
                          TextButton(
                            key: ValueKey('select-motion-page-$index'),
                            onPressed: () => setState(() {
                              selected = index;
                              route = 'route-$index';
                            }),
                            child: Text('Select $index'),
                          ),
                      ],
                    ),
                    Expanded(
                      child: TopGymMotionStack(
                        index: selected,
                        routeIdentity: route,
                        children: [
                          const _PageCounter(label: 'Page 0'),
                          const _PageCounter(label: 'Page 1'),
                          const _PageCounter(label: 'Page 2'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Page 0'));
      await tester.pump();
      expect(find.text('Page 0: 1'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('select-motion-page-1')));
      await tester.pump();
      expect(find.text('Page 0: 1'), findsNothing);
      expect(find.text('Page 1: 0'), findsOneWidget);
      expect(TopGymMotion.routeReveal, const Duration(milliseconds: 280));
      final motionStack = tester.widget<Stack>(
        find
            .descendant(
              of: find.byType(TopGymMotionStack),
              matching: find.byType(Stack),
            )
            .first,
      );
      expect(
        motionStack.children
            .whereType<Positioned>()
            .map((positioned) => positioned.child)
            .whereType<Offstage>()
            .where((surface) => !surface.offstage)
            .length,
        1,
        reason: 'Only the committed route may paint and receive semantics.',
      );
      final initialOpacity = tester.widget<Opacity>(
        find.byKey(const ValueKey('fluid-route-opacity')),
      );
      expect(initialOpacity.opacity, lessThan(1));
      final initialTransform = tester.widget<Transform>(
        find.byKey(const ValueKey('fluid-route-translation')),
      );
      expect(initialTransform.transform.getTranslation().y, greaterThan(0));
      expect(find.byType(ClipPath), findsNothing);

      await tester.tap(find.byKey(const ValueKey('select-motion-page-2')));
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text('Page 1: 0'), findsNothing);
      expect(find.text('Page 2: 0'), findsOneWidget);
      final activeSurfaces = List.generate(3, (index) => index)
          .map(
            (index) => tester.widget<Offstage>(
              find.byKey(ValueKey('route-offstage-$index')),
            ),
          )
          .where((surface) => !surface.offstage)
          .length;
      expect(activeSurfaces, 1);
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Opacity>(find.byKey(const ValueKey('fluid-route-opacity')))
            .opacity,
        1,
      );
      expect(
        tester
            .widget<Transform>(
              find.byKey(const ValueKey('fluid-route-translation')),
            )
            .transform
            .getTranslation()
            .y,
        closeTo(0, .001),
      );
      await tester.tap(find.byKey(const ValueKey('select-motion-page-0')));
      await tester.pumpAndSettle();
      expect(find.text('Page 0: 1'), findsOneWidget);
      expect(find.text('Page 1: 0'), findsNothing);
      expect(find.text('Page 2: 0'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('route page is replaced synchronously before its entrance', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () => setState(() => selected = 1),
                  child: const Text('Open destination'),
                ),
                Expanded(
                  child: TopGymMotionStack(
                    index: selected,
                    children: const [
                      _BuildProbePage(key: ValueKey('source'), title: 'Source'),
                      _BuildProbePage(
                        key: ValueKey('destination'),
                        title: 'Destination',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Source'), findsOneWidget);
    await tester.tap(find.text('Open destination'));
    await tester.pump();
    expect(find.text('Source'), findsNothing);
    expect(find.text('Destination'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('shared button motion is tokenized', () {
    final theme = buildTopGymTheme(Brightness.light);
    expect(
      theme.filledButtonTheme.style?.animationDuration,
      TopGymMotion.micro,
    );
    expect(theme.iconButtonTheme.style?.animationDuration, TopGymMotion.micro);
  });

  test('reduced-motion preference round-trips through local settings', () {
    const settings = SystemSettings(reduceMotion: true);
    final restored = SystemSettings.fromStorageMap(settings.toStorageMap());
    expect(restored.reduceMotion, isTrue);
    expect(restored, settings);
  });

  testWidgets('local reduced-motion setting removes button transitions', (
    tester,
  ) async {
    ThemeData? resolvedTheme;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            resolvedTheme = TopGymMotion.applyToTheme(
              context,
              Theme.of(context),
              reduceMotion: true,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(
      resolvedTheme!.filledButtonTheme.style!.animationDuration,
      Duration.zero,
    );
    expect(
      resolvedTheme!.iconButtonTheme.style!.animationDuration,
      Duration.zero,
    );
  });

  testWidgets('notification entrance respects reduced motion and dismisses', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TopGymMotionScope(
          reduceMotion: true,
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => TopGymNotification.show(context, 'Saved'),
                child: const Text('Notify'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Notify'));
    await tester.pump();
    final notification = find.byKey(const ValueKey('top-gym-notification'));
    expect(notification, findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(notification, findsNothing);
  });

  testWidgets('notification is click-through and cleans up with its overlay', (
    tester,
  ) async {
    var underlayTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TopGymMotionScope(
          reduceMotion: false,
          child: Builder(
            builder: (context) => Scaffold(
              body: Stack(
                children: [
                  Positioned(
                    left: 16,
                    top: 16,
                    width: 100,
                    height: 80,
                    child: TextButton(
                      key: const ValueKey('notification-underlay-action'),
                      onPressed: () => underlayTaps++,
                      child: const Text('Underlay'),
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: () =>
                          TopGymNotification.show(context, 'Saved'),
                      child: const Text('Notify'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Notify'));
    await tester.pump();
    expect(find.byKey(const ValueKey('top-gym-notification')), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('notification-underlay-action')),
    );
    expect(underlayTaps, 1);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });
}

class _PageCounter extends StatefulWidget {
  const _PageCounter({required this.label});

  final String label;

  @override
  State<_PageCounter> createState() => _PageCounterState();
}

class _PageCounterState extends State<_PageCounter> {
  int value = 0;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Heading ${widget.label}'),
        Text('Details ${widget.label}'),
        Text('${widget.label}: $value'),
        TextButton(
          onPressed: () => setState(() => value++),
          child: Text('Add ${widget.label}'),
        ),
      ],
    ),
  );
}

class _BuildProbePage extends StatelessWidget {
  const _BuildProbePage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Center(child: Text(title));
}
