import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/freshly_theme.dart';
import 'core/widgets/freshly_widgets.dart';
import 'features/analytics/analytics_screen.dart';
import 'features/auth/forgot_password_screen.dart';
import 'features/auth/landing_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/auth/reset_password_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/households/household_detail_screen.dart';
import 'features/households/household_selector_screen.dart';
import 'features/inventory/inventory_detail_screen.dart';
import 'features/inventory/inventory_form_screen.dart';
import 'features/inventory/inventory_list_screen.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/planner/planner_screen.dart';
import 'features/scanner/scan_review_screen.dart';
import 'features/scanner/scan_screen.dart';

final _mobileRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const LandingScreen()),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const LoginScreen()),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const RegisterScreen()),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const ForgotPasswordScreen()),
    ),
    GoRoute(
      path: '/reset-password',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const ResetPasswordScreen()),
    ),
    GoRoute(
      path: '/dashboard',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const DashboardScreen()),
    ),
    GoRoute(
      path: '/inventory',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const InventoryListScreen()),
    ),
    GoRoute(
      path: '/inventory/new',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const InventoryFormScreen()),
    ),
    GoRoute(
      path: '/inventory/:itemId/edit',
      builder: (context, state) => _staggerPage(
        state.uri.path,
        InventoryFormScreen(itemId: state.pathParameters['itemId']!),
      ),
    ),
    GoRoute(
      path: '/inventory/:itemId',
      builder: (context, state) => _staggerPage(
        state.uri.path,
        InventoryDetailScreen(itemId: state.pathParameters['itemId']!),
      ),
    ),
    GoRoute(
      path: '/planner',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const PlannerScreen()),
    ),
    GoRoute(
      path: '/analytics',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const AnalyticsScreen()),
    ),
    GoRoute(
      path: '/notifications',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const NotificationsScreen()),
    ),
    GoRoute(
      path: '/households',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const HouseholdSelectorScreen()),
    ),
    GoRoute(
      path: '/households/:householdId',
      builder: (context, state) => _staggerPage(
        state.uri.path,
        HouseholdDetailScreen(
          householdId: state.pathParameters['householdId']!,
        ),
      ),
    ),
    GoRoute(
      path: '/scan',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const ScanScreen()),
    ),
    GoRoute(
      path: '/scan/review',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const ScanReviewScreen()),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const _NotImplementedScreen()),
    ),
    GoRoute(
      path: '/settings/sync-queue',
      builder: (context, state) =>
          _staggerPage(state.uri.path, const _NotImplementedScreen()),
    ),
  ],
);

Widget _staggerPage(String location, Widget child) => FreshlyCardStaggerScope(
      key: ValueKey(location),
      child: child,
    );

class FreshlyMobileApp extends StatelessWidget {
  const FreshlyMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Freshly',
      theme: buildFreshlyTheme(),
      routerConfig: _mobileRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}

class _NotImplementedScreen extends StatelessWidget {
  const _NotImplementedScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Freshly')),
      body: const Center(
        child: Text('This screen is not available in the current app build.'),
      ),
    );
  }
}
