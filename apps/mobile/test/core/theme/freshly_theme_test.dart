import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:freshly_mobile/core/theme/freshly_theme.dart';

void main() {
  test('buildFreshlyTheme returns a Material 3 theme with themed cards', () {
    final theme = buildFreshlyTheme();

    expect(theme.useMaterial3, isTrue);
    expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
    expect(theme.dialogTheme.shape, isA<RoundedRectangleBorder>());
  });

  testWidgets('page routes pop in without sliding on iOS', (tester) async {
    late BuildContext homeContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFreshlyTheme().copyWith(platform: TargetPlatform.iOS),
        home: Builder(
          builder: (context) {
            homeContext = context;
            return const Text('Home');
          },
        ),
      ),
    );

    Navigator.of(homeContext).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => const Text('Details'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.byType(SlideTransition), findsNothing);
    expect(find.byType(ScaleTransition), findsWidgets);
    expect(find.byType(FadeTransition), findsWidgets);
  });

  testWidgets('page routes skip custom transitions when motion is disabled',
      (tester) async {
    final theme = buildFreshlyTheme().copyWith(platform: TargetPlatform.iOS);
    final route = MaterialPageRoute<void>(
      builder: (context) => const Text('Details'),
    );
    const child = Text('Details');
    final transitionsBuilder =
        theme.pageTransitionsTheme.builders[TargetPlatform.iOS]!;

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) => transitionsBuilder.buildTransitions<void>(
              route,
              context,
              const AlwaysStoppedAnimation<double>(1),
              const AlwaysStoppedAnimation<double>(1),
              child,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Details'), findsOneWidget);
    expect(tester.widget(find.text('Details')), same(child));
    expect(find.byType(SlideTransition), findsNothing);
    expect(find.byType(ScaleTransition), findsNothing);
    expect(find.byType(FadeTransition), findsNothing);
  });
}
