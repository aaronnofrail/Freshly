import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freshly_mobile/core/theme/freshly_theme.dart';
import 'package:freshly_mobile/core/widgets/freshly_pop_dialog.dart';
import 'package:freshly_mobile/core/widgets/freshly_widgets.dart';

void main() {
  testWidgets('dialogs use fade and scale without sliding', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFreshlyTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showFreshlyPopDialog<void>(
                context: context,
                builder: (context) => const Text('Dialog content'),
              ),
              child: const Text('Open dialog'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open dialog'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Dialog content'), findsOneWidget);
    expect(find.byType(SlideTransition), findsNothing);
    expect(find.byType(ScaleTransition), findsWidgets);
    expect(find.byType(FadeTransition), findsWidgets);
  });

  testWidgets('cards pop in and scale on press without sliding',
      (tester) async {
    const cardKey = ValueKey('motion-card');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFreshlyTheme(),
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FreshlyCard(
                  key: cardKey,
                  onTap: () {},
                  child: const Text('Card action'),
                ),
                FreshlyPillButton(
                  label: 'Button action',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final card = find.byKey(cardKey);
    final cardFade = find.descendant(
      of: card,
      matching: find.byType(FadeTransition),
    );
    expect(tester.widget<FadeTransition>(cardFade).opacity.value, lessThan(1));

    await tester.pumpAndSettle();
    expect(tester.widget<FadeTransition>(cardFade).opacity.value, 1);
    expect(find.byType(SlideTransition), findsNothing);

    final cardGesture = await tester.startGesture(
      tester.getCenter(find.text('Card action')),
    );
    await tester.pump(const Duration(milliseconds: 160));
    final cardScale = find.descendant(
      of: card,
      matching: find.byType(AnimatedScale),
    );
    expect(
        tester.widget<AnimatedScale>(cardScale).scale, closeTo(0.985, 0.001));
    await cardGesture.up();
    await tester.pumpAndSettle();

    final button = find.byType(FreshlyPillButton);
    final buttonGesture = await tester.startGesture(
      tester.getCenter(find.text('Button action')),
    );
    await tester.pump(const Duration(milliseconds: 160));
    final buttonScale = find.descendant(
      of: button,
      matching: find.byType(AnimatedScale),
    );
    expect(
        tester.widget<AnimatedScale>(buttonScale).scale, closeTo(0.95, 0.001));
    await buttonGesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('cards enter with a visible per-card stagger', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFreshlyTheme(),
        home: FreshlyAtmosphericScaffold(
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < 3; index++)
                FreshlyCard(
                  key: ValueKey('stagger-card-$index'),
                  child: Text('Card $index'),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 50));

    double opacityForCard(int index) {
      final fade = find.descendant(
        of: find.byKey(ValueKey('stagger-card-$index')),
        matching: find.byType(FadeTransition),
      );
      return tester.widget<FadeTransition>(fade).opacity.value;
    }

    expect(opacityForCard(0), greaterThan(opacityForCard(1)));
    expect(opacityForCard(1), greaterThan(opacityForCard(2)));

    await tester.pumpAndSettle();
    expect(opacityForCard(0), 1);
    expect(opacityForCard(1), 1);
    expect(opacityForCard(2), 1);
  });

  testWidgets('cards and buttons respect reduced motion settings',
      (tester) async {
    const cardKey = ValueKey('reduced-motion-card');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFreshlyTheme(),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: FreshlyAtmosphericScaffold(
            body: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FreshlyCard(
                  key: cardKey,
                  child: Text('Reduced motion'),
                ),
                FreshlyPillButton(
                  label: 'Reduced motion button',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(
      find.descendant(
        of: find.byKey(cardKey),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(cardKey),
        matching: find.byType(ScaleTransition),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(cardKey),
        matching: find.byType(ClipRRect),
      ),
      findsOneWidget,
    );
    final buttonScale = tester.widget<AnimatedScale>(
      find.descendant(
        of: find.byType(FreshlyPillButton),
        matching: find.byType(AnimatedScale),
      ),
    );
    expect(buttonScale.scale, 1);
    expect(buttonScale.duration, Duration.zero);

    final buttonGesture = await tester.startGesture(
      tester.getCenter(find.text('Reduced motion button')),
    );
    await tester.pump(const Duration(milliseconds: 160));
    expect(
      tester
          .widget<AnimatedScale>(
            find.descendant(
              of: find.byType(FreshlyPillButton),
              matching: find.byType(AnimatedScale),
            ),
          )
          .scale,
      1,
    );
    await buttonGesture.up();
  });

  testWidgets('dialogs skip custom transitions when motion is disabled',
      (tester) async {
    final navigatorObserver = _RecordingNavigatorObserver();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFreshlyTheme(),
        navigatorObservers: [navigatorObserver],
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showFreshlyPopDialog<void>(
                  context: context,
                  builder: (context) => const Text('Reduced motion dialog'),
                ),
                child: const Text('Open reduced motion dialog'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open reduced motion dialog'));
    await tester.pump();

    expect(find.text('Reduced motion dialog'), findsOneWidget);
    final dialogRoute = navigatorObserver.lastPushedRoute! as ModalRoute<void>;
    expect(dialogRoute.transitionDuration, Duration.zero);

    const transitionChild = Text('Transition child');
    final transitionedChild = dialogRoute.buildTransitions(
      tester.element(find.text('Open reduced motion dialog')),
      const AlwaysStoppedAnimation<double>(1),
      const AlwaysStoppedAnimation<double>(1),
      transitionChild,
    );
    expect(transitionedChild, same(transitionChild));
  });
}

class _RecordingNavigatorObserver extends NavigatorObserver {
  Route<dynamic>? lastPushedRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastPushedRoute = route;
    super.didPush(route, previousRoute);
  }
}
