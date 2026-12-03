import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:freshly_mobile/core/theme/freshly_tokens.dart';
import 'package:freshly_mobile/core/widgets/freshly_widgets.dart';
import 'package:freshly_mobile/preview/preview_app.dart';
import 'package:freshly_mobile/preview/preview_overrides.dart';

Future<void> _pumpPreviewAtDashboard(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: buildFreshlyPreviewOverrides(),
      child: const FreshlyPreviewApp(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 1100));
  await tester.pumpAndSettle();

  final greeting = find.text('Hi, Arundaffa Nahara');
  final routeContext = greeting.evaluate().isNotEmpty
      ? tester.element(greeting)
      : tester.element(
          find.text('Keep household food fresh, visible, and used on time.'),
        );
  GoRouter.of(routeContext).go('/dashboard');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'preview starts with splash and reaches dashboard as Arundaffa after auth',
      (tester) async {
    tester.view.physicalSize = const Size(396, 660);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: buildFreshlyPreviewOverrides(),
        child: const FreshlyPreviewApp(),
      ),
    );
    await tester.pump();

    expect(find.text('A fresher pantry starts here.'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    final router = GoRouter.of(
      tester.element(find.text('A fresher pantry starts here.')),
    );

    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/');
    expect(find.text('HOUSEHOLD FOOD INTELLIGENCE'), findsOneWidget);

    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'arundaffa@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'demo-password');
    await tester.tap(
      find.widgetWithText(FreshlyPillButton, 'Sign In'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hi, Arundaffa Nahara'), findsOneWidget);

    GoRouter.of(tester.element(find.text('Hi, Arundaffa Nahara')))
        .go('/register');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Another Name');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'another@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'demo-password');
    await tester.enterText(find.byType(TextFormField).at(3), 'demo-password');
    await tester.tap(
      find.widgetWithText(FreshlyPillButton, 'Create Account'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hi, Arundaffa Nahara'), findsOneWidget);
  });

  testWidgets('preview is constrained to a centered phone viewport',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpPreviewAtDashboard(tester);

    final viewport = tester.getRect(
      find.byKey(const ValueKey('preview-app-viewport')),
    );
    expect(viewport.size, const Size(396, 660));
    expect(viewport.center, const Offset(720, 450));
    final background = tester.getRect(
      find.byKey(const ValueKey('preview-atmospheric-background')),
    );
    expect(background.left, viewport.left);
    expect(background.top, viewport.top);
    expect(background.right, viewport.right);
    expect(background.bottom, viewport.bottom);

    tester.view.physicalSize = const Size(320, 640);
    await _pumpPreviewAtDashboard(tester);

    final compactViewport = tester.getRect(
      find.byKey(const ValueKey('preview-app-viewport')),
    );
    expect(compactViewport.width, 320);
    expect(compactViewport.height, closeTo(320 * 660 / 396, 0.001));
    expect(compactViewport.center.dx, closeTo(160, 0.001));
    expect(compactViewport.center.dy, closeTo(320, 0.001));
  });

  testWidgets(
      'preview navbar hides on downward scroll and returns on upward scroll',
      (tester) async {
    tester.view.physicalSize = const Size(396, 660);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpPreviewAtDashboard(tester);

    final navVisibility = find.byKey(const ValueKey('preview-nav-visibility'));
    expect(tester.widget<AnimatedSlide>(navVisibility).offset, Offset.zero);
    final navCardFinder = find.byKey(const ValueKey('preview-nav-card'));
    final navDecoration =
        tester.widget<Container>(navCardFinder).decoration! as BoxDecoration;
    expect(navDecoration.color, FreshlyColors.glassSurface);
    expect(navDecoration.borderRadius, FreshlyRadii.pillRadius);
    expect(navDecoration.border?.top.color, FreshlyColors.glassBorder);
    expect(
      find.ancestor(
        of: navCardFinder,
        matching: find.byType(BackdropFilter),
      ),
      findsOneWidget,
    );

    await tester.drag(find.byType(ListView).first, const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedSlide>(navVisibility).offset,
      const Offset(0, 1),
    );

    await tester.drag(find.byType(ListView).first, const Offset(0, 320));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedSlide>(navVisibility).offset, Offset.zero);
  });

  testWidgets('preview navigation opens existing feature screens',
      (tester) async {
    tester.view.physicalSize = const Size(396, 660);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpPreviewAtDashboard(tester);

    final shellScaffold = tester.widget<Scaffold>(
      find.byKey(const ValueKey('preview-navigation-scaffold')),
    );
    expect(shellScaffold.extendBody, isTrue);
    expect(shellScaffold.backgroundColor, Colors.transparent);

    final viewportHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final navBounds =
        tester.getRect(find.byKey(const ValueKey('preview-nav-card')));
    expect(navBounds.bottom, greaterThan(viewportHeight - 24));
    final navDecoration = tester
        .widget<Container>(find.byKey(const ValueKey('preview-nav-card')))
        .decoration! as BoxDecoration;
    expect(navDecoration.borderRadius, FreshlyRadii.pillRadius);
    final contentBounds =
        tester.getRect(find.byKey(const ValueKey('preview-content-area')));
    expect(contentBounds.bottom, viewportHeight);
    expect(contentBounds.bottom, greaterThan(navBounds.top));
    final scrollBounds = tester.getRect(find.byType(ListView).first);
    expect(scrollBounds.bottom, greaterThan(navBounds.top));
    final disclaimer = find.textContaining(
        'Freshly provides consumption decision support signals');
    await tester.dragUntilVisible(
      disclaimer,
      find.byType(Scrollable).first,
      const Offset(0, -1600),
    );
    await tester.pumpAndSettle();
    expect(disclaimer, findsOneWidget);
    await tester.ensureVisible(disclaimer);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AnimatedSlide>(
            find.byKey(const ValueKey('preview-nav-visibility')),
          )
          .offset,
      const Offset(0, 1),
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 320));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AnimatedSlide>(
            find.byKey(const ValueKey('preview-nav-visibility')),
          )
          .offset,
      Offset.zero,
    );

    expect(find.byKey(const ValueKey('preview-nav-inbox')), findsNothing);
    expect(
        find.byKey(const ValueKey('preview-route-/dashboard')), findsOneWidget);
    final greeting = find.text('Hi, Arundaffa Nahara');
    final householdSelector = find.text('Maple Street Kitchen');
    final appBarBounds = tester.getRect(find.byType(AppBar).first);
    expect(
      tester.getRect(greeting).top - appBarBounds.top,
      greaterThanOrEqualTo(10),
    );
    expect(
      tester.getRect(householdSelector).top - tester.getRect(greeting).bottom,
      greaterThanOrEqualTo(FreshlySpacing.s2),
    );

    final homeCenter = tester.getCenter(
      find.byKey(const ValueKey('preview-nav-dashboard')),
    );
    expect(
      homeCenter.dx,
      closeTo(
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
        1,
      ),
    );
    final homePill = find.byKey(const ValueKey('preview-nav-dashboard-pill'));
    final homeButton = find.byKey(const ValueKey('preview-nav-dashboard'));
    expect(tester.getRect(homePill), tester.getRect(homeButton));
    expect(
      find.descendant(
        of: homePill,
        matching: find.byType(ScaleTransition),
      ),
      findsWidgets,
    );
    final homeSize = tester.getSize(homePill);
    expect(homeSize.width, greaterThan(homeSize.height));
    expect(
      homeSize.height,
      greaterThan(
        tester
            .getSize(find.byKey(const ValueKey('preview-nav-inventory-pill')))
            .height,
      ),
    );
    final inventoryPill = tester
        .getSize(find.byKey(const ValueKey('preview-nav-inventory-pill')));
    expect(inventoryPill.width, greaterThan(inventoryPill.height));
    expect(
      find.descendant(of: homePill, matching: find.text('Home')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('preview-nav-inventory-pill')),
        matching: find.text('Stock'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('preview-nav-planner-pill')),
        matching: find.text('Plan'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('preview-nav-analytics-pill')),
        matching: find.text('Stats'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('preview-nav-households-pill')),
        matching: find.text('House'),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('preview-nav-inventory')))
          .label,
      'Inventory',
    );
    Finder indicatorFor(String destination) =>
        find.byKey(ValueKey('preview-nav-$destination-indicator'));
    void expectOnlyIndicator(String destination) {
      for (final name in [
        'inventory',
        'planner',
        'dashboard',
        'analytics',
        'households',
      ]) {
        expect(
          indicatorFor(name),
          name == destination ? findsOneWidget : findsNothing,
        );
      }
    }

    final activeIndicator = indicatorFor('dashboard');
    expect(
      (tester.widget<Container>(activeIndicator).decoration! as BoxDecoration)
          .color,
      FreshlyColors.accent,
    );
    expect(
      tester.getRect(activeIndicator).center.dx,
      closeTo(homeCenter.dx, 1),
    );
    expectOnlyIndicator('dashboard');

    GoRouter.of(tester.element(
      find.byKey(const ValueKey('preview-route-/dashboard')),
    )).push('/notifications');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('preview-route-/notifications')),
      findsOneWidget,
    );

    final inventoryButton = find.byKey(const ValueKey('preview-nav-inventory'));
    final inventoryCenter = tester.getCenter(inventoryButton).dx;
    await tester.tap(inventoryButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 210));
    expect(
      tester.getRect(indicatorFor('dashboard')).center.dx,
      closeTo(homeCenter.dx, 1),
    );
    expect(
      tester.getRect(indicatorFor('inventory')).center.dx,
      closeTo(inventoryCenter, 1),
    );
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('preview-route-/inventory')), findsOneWidget);
    expect(indicatorFor('dashboard'), findsNothing);
    expect(indicatorFor('inventory'), findsOneWidget);
    expect(
      tester.getRect(indicatorFor('inventory')).center.dx,
      closeTo(inventoryCenter, 1),
    );
    expectOnlyIndicator('inventory');

    await tester.tap(find.byKey(const ValueKey('preview-nav-planner')));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('preview-route-/planner')), findsOneWidget);
    expectOnlyIndicator('planner');
    expect(
      tester.getRect(indicatorFor('planner')).center.dx,
      closeTo(
        tester.getCenter(find.byKey(const ValueKey('preview-nav-planner'))).dx,
        1,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('preview-nav-analytics')));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('preview-route-/analytics')), findsOneWidget);
    expectOnlyIndicator('analytics');
    expect(
      tester.getRect(indicatorFor('analytics')).center.dx,
      closeTo(
        tester
            .getCenter(find.byKey(const ValueKey('preview-nav-analytics')))
            .dx,
        1,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('preview-nav-households')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('preview-route-/households')),
      findsOneWidget,
    );
    expectOnlyIndicator('households');
    expect(
      tester.getRect(indicatorFor('households')).center.dx,
      closeTo(
        tester
            .getCenter(find.byKey(const ValueKey('preview-nav-households')))
            .dx,
        1,
      ),
    );
  });
}
