import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/freshly_motion.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _welcomeTimer;

  @override
  void initState() {
    super.initState();
    _welcomeTimer = Timer(const Duration(milliseconds: 1050), () {
      if (mounted) context.go('/login');
    });
  }

  @override
  void dispose() {
    _welcomeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final textTheme = Theme.of(context).textTheme;
    final animationDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 700);

    return FreshlyAtmosphericScaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(FreshlySpacing.s6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Semantics(
              container: true,
              liveRegion: true,
              label: 'Loading Freshly',
              child: ExcludeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: disableAnimations ? 1 : 0.9,
                        end: 1,
                      ),
                      duration: animationDuration,
                      curve: FreshlyMotion.popCurve,
                      builder: (context, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: const BoxDecoration(
                          color: FreshlyColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: FreshlyElevation.cardShadow,
                        ),
                        child: const Icon(
                          Icons.eco_rounded,
                          color: FreshlyColors.textOnPrimary,
                          size: 36,
                        ),
                      ),
                    ),
                    const SizedBox(height: FreshlySpacing.s4),
                    Text(
                      'freshly.',
                      style: textTheme.headlineMedium?.copyWith(
                        fontFamily: FreshlyTypography.displayFont,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: FreshlyColors.ink,
                      ),
                    ),
                    const SizedBox(height: FreshlySpacing.s2),
                    Text(
                      'A fresher pantry starts here.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: FreshlyColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: FreshlySpacing.s6),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.02, end: 0.92),
                      duration: animationDuration,
                      curve: FreshlyMotion.smoothCurve,
                      builder: (context, progress, _) => ClipRRect(
                        borderRadius: FreshlyRadii.pillRadius,
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 4,
                          backgroundColor: FreshlyColors.primaryLight,
                          color: FreshlyColors.primary,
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
    );
  }
}
