import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freshly_mobile/core/theme/freshly_theme.dart';
import 'package:freshly_mobile/core/widgets/freshly_pop_dialog.dart';

void main() {
  testWidgets('presents dialogs with fade and pop instead of sliding',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFreshlyTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showFreshlyPopDialog<void>(
                  context: context,
                  builder: (context) => const Text('Dialog content'),
                ),
                child: const Text('Open dialog'),
              ),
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
}
