import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:go_router/go_router.dart';

import '../core/theme/freshly_motion.dart';
import '../core/theme/freshly_theme.dart';
import '../core/theme/freshly_tokens.dart';
import '../core/widgets/freshly_widgets.dart';
import '../features/analytics/analytics_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/reset_password_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/households/household_detail_screen.dart';
import '../features/households/household_selector_screen.dart';
import '../features/inventory/inventory_detail_screen.dart';
import '../features/inventory/inventory_form_screen.dart';
import '../features/inventory/inventory_list_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/planner/planner_screen.dart';
import 'preview_fixtures.dart';

final _previewRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
    GoRoute(
      path: '/',
      redirect: (context, state) => '/login',
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(
        initialEmail: previewAuthEmail,
        initialPassword: previewAuthPassword,
      ),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(
        initialDisplayName: previewAuthDisplayName,
        initialEmail: previewAuthEmail,
        initialPassword: previewAuthPassword,
      ),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: '/reset-password',
      builder: (context, state) => const ResetPasswordScreen(),
    ),
    ShellRoute(
      builder: (context, state, child) => _PreviewNavigationShell(
        location: state.uri.path,
        child: FreshlyCardStaggerScope(
          key: ValueKey(state.uri.path),
          child: child,
        ),
      ),
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: '/inventory',
          builder: (context, state) => const InventoryListScreen(),
        ),
        GoRoute(
          path: '/inventory/new',
          builder: (context, state) => const InventoryFormScreen(),
        ),
        GoRoute(
          path: '/inventory/:itemId/edit',
          builder: (context, state) => InventoryFormScreen(
            itemId: state.pathParameters['itemId']!,
          ),
        ),
        GoRoute(
          path: '/inventory/:itemId',
          builder: (context, state) => InventoryDetailScreen(
            itemId: state.pathParameters['itemId']!,
          ),
        ),
        GoRoute(
          path: '/planner',
          builder: (context, state) => const PlannerScreen(),
        ),
        GoRoute(
          path: '/analytics',
          builder: (context, state) => const AnalyticsScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationsScreen(),
        ),
        GoRoute(
          path: '/households',
          builder: (context, state) => const HouseholdSelectorScreen(),
        ),
        GoRoute(
          path: '/households/:householdId',
          builder: (context, state) => HouseholdDetailScreen(
            householdId: state.pathParameters['householdId']!,
          ),
        ),
        GoRoute(
          path: '/scan',
          builder: (context, state) => const _PreviewUnavailableScreen(
            title: 'Camera scanner unavailable',
            message:
                'Camera and image-picker features are disabled in Web Preview. Add food manually to explore inventory.',
            actionLabel: 'Open inventory',
            actionPath: '/inventory',
          ),
        ),
        GoRoute(
          path: '/scan/review',
          builder: (context, state) => const _PreviewUnavailableScreen(
            title: 'Scan review unavailable',
            message:
                'AI scan review needs the mobile scanner and backend, so it is not part of this local preview.',
            actionLabel: 'Open inventory',
            actionPath: '/inventory',
          ),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const _PreviewUnavailableScreen(
            title: 'Settings are not in this preview',
            message:
                'This preview focuses on the existing household, inventory, planner, and analytics screens.',
            actionLabel: 'Back to dashboard',
            actionPath: '/dashboard',
          ),
        ),
        GoRoute(
          path: '/settings/sync-queue',
          builder: (context, state) => const _PreviewUnavailableScreen(
            title: 'Sync queue unavailable',
            message:
                'Web Preview uses an in-memory local session and does not connect to sync or backend services.',
            actionLabel: 'Back to dashboard',
            actionPath: '/dashboard',
          ),
        ),
      ],
    ),
  ],
);

class FreshlyPreviewApp extends StatelessWidget {
  const FreshlyPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Freshly',
      theme: buildFreshlyTheme(),
      routerConfig: _previewRouter,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final scale = math.min(
              1.0,
              math.min(
                constraints.maxWidth / 396,
                constraints.maxHeight / 660,
              ),
            );
            final viewportSize = Size(396 * scale, 660 * scale);

            return ColoredBox(
              color: FreshlyColors.background,
              child: Center(
                child: SizedBox(
                  key: const ValueKey('preview-app-viewport'),
                  width: viewportSize.width,
                  height: viewportSize.height,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(size: viewportSize),
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _PreviewNavigationShell extends StatefulWidget {
  const _PreviewNavigationShell({
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  @override
  State<_PreviewNavigationShell> createState() =>
      _PreviewNavigationShellState();
}

class _PreviewNavigationShellState extends State<_PreviewNavigationShell> {
  static const _paths = [
    '/inventory',
    '/planner',
    '/dashboard',
    '/analytics',
    '/households',
  ];
  static const _navigationBarHeight = 80.0;

  int get _selectedIndex {
    final index = _paths.indexWhere(
      (path) => widget.location == path || widget.location.startsWith('$path/'),
    );
    return index < 0 ? 2 : index;
  }

  bool _navigationBarVisible = true;

  bool _handleUserScroll(UserScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }

    if (notification.direction == ScrollDirection.idle) {
      return false;
    }

    final visible = notification.direction == ScrollDirection.forward;
    if (visible != _navigationBarVisible) {
      setState(() => _navigationBarVisible = visible);
    }
    return false;
  }

  Widget _destinationButton(
    BuildContext context, {
    required String path,
    required String label,
    required String compactLabel,
    required IconData icon,
    required IconData selectedIcon,
  }) {
    final selected = _selectedIndex == _paths.indexOf(path);
    final isHome = path == '/dashboard';
    final keyName = path.substring(1);
    return Expanded(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final disableAnimations = MediaQuery.of(context).disableAnimations;
          final desiredWidth = isHome ? 124.0 : 108.0;
          final availableWidth = constraints.maxWidth;
          final buttonWidth = availableWidth < 0
              ? 0.0
              : availableWidth < desiredWidth
                  ? availableWidth
                  : desiredWidth;

          return Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              Center(
                child: AnimatedSwitcher(
                  duration: disableAnimations
                      ? Duration.zero
                      : FreshlyMotion.navigationIndicatorDuration,
                  transitionBuilder: (child, animation) {
                    if (disableAnimations) {
                      return child;
                    }

                    final scale = Tween<double>(
                      begin: FreshlyMotion.navigationIndicatorScaleBegin,
                      end: 1,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: FreshlyMotion.popCurve,
                        reverseCurve: FreshlyMotion.settleCurve,
                      ),
                    );

                    return FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: scale,
                        child: child,
                      ),
                    );
                  },
                  child: selected
                      ? Container(
                          key: ValueKey('preview-nav-$keyName-indicator'),
                          width: constraints.maxWidth,
                          height: isHome ? 56 : 52,
                          decoration: const BoxDecoration(
                            color: FreshlyColors.accent,
                            borderRadius: FreshlyRadii.pillRadius,
                          ),
                        )
                      : SizedBox.shrink(
                          key: ValueKey(
                            'preview-nav-$keyName-indicator-inactive',
                          ),
                        ),
                ),
              ),
              Semantics(
                button: true,
                selected: selected,
                label: label,
                child: Center(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: ValueKey('preview-nav-$keyName'),
                      borderRadius: FreshlyRadii.pillRadius,
                      hoverColor:
                          FreshlyColors.primaryLight.withValues(alpha: 0.65),
                      onTap: () => context.go(path),
                      child: Container(
                        key: ValueKey('preview-nav-$keyName-pill'),
                        width: buttonWidth,
                        height: isHome ? 56 : 52,
                        padding: const EdgeInsets.symmetric(
                          horizontal: FreshlySpacing.s1,
                          vertical: FreshlySpacing.s1,
                        ),
                        decoration: const BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: FreshlyRadii.pillRadius,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedSwitcher(
                              duration: disableAnimations
                                  ? Duration.zero
                                  : FreshlyMotion.navigationIconDuration,
                              transitionBuilder: (child, animation) {
                                if (disableAnimations) {
                                  return child;
                                }

                                final scale = Tween<double>(
                                  begin: FreshlyMotion.navigationIconScaleBegin,
                                  end: 1,
                                ).animate(
                                  CurvedAnimation(
                                    parent: animation,
                                    curve: FreshlyMotion.popCurve,
                                    reverseCurve: FreshlyMotion.settleCurve,
                                  ),
                                );

                                return FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: scale,
                                    child: child,
                                  ),
                                );
                              },
                              child: Icon(
                                isHome || selected ? selectedIcon : icon,
                                key: ValueKey(
                                  isHome || selected ? selectedIcon : icon,
                                ),
                                size: isHome ? 26 : 21,
                                color: selected
                                    ? FreshlyColors.primary
                                    : FreshlyColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: FreshlySpacing.s1),
                            ExcludeSemantics(
                              child: Text(
                                compactLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isHome || selected
                                      ? FreshlyColors.primary
                                      : FreshlyColors.textSecondary,
                                  fontSize: isHome ? 10 : 9,
                                  fontWeight: isHome || selected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('preview-navigation-scaffold'),
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const FreshlyAtmosphericBackground(
            key: ValueKey('preview-atmospheric-background'),
          ),
          Builder(
            builder: (context) => MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: SizedBox.expand(
                key: const ValueKey('preview-content-area'),
                child: NotificationListener<UserScrollNotification>(
                  onNotification: _handleUserScroll,
                  child: KeyedSubtree(
                    key: ValueKey('preview-route-${widget.location}'),
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: AnimatedSlide(
        key: const ValueKey('preview-nav-visibility'),
        offset: _navigationBarVisible ? Offset.zero : const Offset(0, 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : FreshlyMotion.navigationBarDuration,
        curve: FreshlyMotion.navigationBarCurve,
        child: IgnorePointer(
          ignoring: !_navigationBarVisible,
          child: ExcludeSemantics(
            excluding: !_navigationBarVisible,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(
                FreshlySpacing.s4,
                0,
                FreshlySpacing.s4,
                FreshlySpacing.s3,
              ),
              child: SizedBox(
                height: _navigationBarHeight,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 840),
                    child: Container(
                      decoration: const BoxDecoration(
                        borderRadius: FreshlyRadii.pillRadius,
                        boxShadow: FreshlyElevation.pillShadow,
                      ),
                      child: ClipRRect(
                        borderRadius: FreshlyRadii.pillRadius,
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                          child: Container(
                            key: const ValueKey('preview-nav-card'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: FreshlySpacing.s2,
                            ),
                            decoration: BoxDecoration(
                              color: FreshlyColors.glassSurface,
                              borderRadius: FreshlyRadii.pillRadius,
                              border: Border.all(
                                color: FreshlyColors.glassBorder,
                                width: FreshlyElevation.borderWidth,
                              ),
                            ),
                            child: Row(
                              children: [
                                _destinationButton(
                                  context,
                                  path: '/inventory',
                                  label: 'Inventory',
                                  compactLabel: 'Stock',
                                  icon: Icons.inventory_2_outlined,
                                  selectedIcon: Icons.inventory_2,
                                ),
                                _destinationButton(
                                  context,
                                  path: '/planner',
                                  label: 'Planner',
                                  compactLabel: 'Plan',
                                  icon: Icons.restaurant_menu_outlined,
                                  selectedIcon: Icons.restaurant_menu,
                                ),
                                _destinationButton(
                                  context,
                                  path: '/dashboard',
                                  label: 'Home',
                                  compactLabel: 'Home',
                                  icon: Icons.dashboard_outlined,
                                  selectedIcon: Icons.dashboard,
                                ),
                                _destinationButton(
                                  context,
                                  path: '/analytics',
                                  label: 'Analytics',
                                  compactLabel: 'Stats',
                                  icon: Icons.insights_outlined,
                                  selectedIcon: Icons.insights,
                                ),
                                _destinationButton(
                                  context,
                                  path: '/households',
                                  label: 'Households',
                                  compactLabel: 'House',
                                  icon: Icons.home_work_outlined,
                                  selectedIcon: Icons.home_work,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewUnavailableScreen extends StatelessWidget {
  const _PreviewUnavailableScreen({
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.actionPath,
  });

  final String title;
  final String message;
  final String actionLabel;
  final String actionPath;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Freshly Preview')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.devices_other_outlined, size: 48),
                const SizedBox(height: 16),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => context.go(actionPath),
                  child: Text(actionLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
