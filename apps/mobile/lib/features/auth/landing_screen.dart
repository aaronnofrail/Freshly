import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';

/// Public landing screen introducing Freshly's household food intelligence.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return FreshlyAtmosphericScaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          FreshlySpacing.s4,
          FreshlySpacing.s3,
          FreshlySpacing.s4,
          FreshlySpacing.s8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Floating white pill header
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: FreshlySpacing.s3,
                vertical: FreshlySpacing.s2,
              ),
              decoration: BoxDecoration(
                color: const Color(0xF2FFFFFF),
                borderRadius: FreshlyRadii.pillRadius,
                border: Border.all(
                  color: FreshlyColors.glassBorder,
                  width: FreshlyElevation.borderWidth,
                ),
                boxShadow: FreshlyElevation.pillShadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: FreshlyColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.eco_outlined,
                      color: FreshlyColors.textOnPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  Text(
                    'freshly.',
                    style: textTheme.titleLarge?.copyWith(
                      fontFamily: FreshlyTypography.displayFont,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: FreshlyColors.ink,
                    ),
                  ),
                  const Spacer(),
                  FreshlyPillButton(
                    label: 'Sign in',
                    variant: FreshlyButtonVariant.ink,
                    compact: true,
                    onPressed: () => context.go('/login'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FreshlySpacing.s6),

            // Hero section
            const FreshlyEyebrow(
              'Household Food Intelligence',
              color: FreshlyColors.primary,
            ),
            const SizedBox(height: FreshlySpacing.s2),
            Text(
              'Keep household food fresh, visible, and used on time.',
              style: textTheme.displaySmall?.copyWith(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                height: 1.1,
                letterSpacing: -0.8,
                color: FreshlyColors.ink,
              ),
            ),
            const SizedBox(height: FreshlySpacing.s3),
            Text(
              'Track kitchen inventory across fridge, freezer, and pantry, understand package dates vs. shelf-life estimates, and cut preventable waste together.',
              style: textTheme.bodyLarge?.copyWith(
                color: FreshlyColors.textSecondary,
              ),
            ),
            const SizedBox(height: FreshlySpacing.s5),

            // Dual Pill CTAs
            FreshlyPillButton(
              label: 'Create Account',
              variant: FreshlyButtonVariant.highlight,
              trailingArrow: true,
              expanded: true,
              onPressed: () => context.go('/register'),
            ),
            const SizedBox(height: FreshlySpacing.s3),
            FreshlyPillButton(
              label: 'Sign In',
              variant: FreshlyButtonVariant.ink,
              expanded: true,
              onPressed: () => context.go('/login'),
            ),
            const SizedBox(height: FreshlySpacing.s6),

            // Bento Capability Tile 1: Glass with nested white inset panel
            FreshlyCard(
              variant: FreshlyCardVariant.glass,
              borderRadius: FreshlyRadii.heroRadius,
              padding: const EdgeInsets.all(FreshlySpacing.s5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const FreshlyEyebrow('Scan Review'),
                      const Spacer(),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: FreshlyColors.surface,
                          borderRadius: FreshlyRadii.controlSmRadius,
                        ),
                        child: const Icon(
                          Icons.document_scanner_outlined,
                          color: FreshlyColors.primary,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: FreshlySpacing.s3),
                  Text(
                    'AI scan with human confirmation',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: FreshlySpacing.s1),
                  Text(
                    'Extract candidate names and package dates from labels — always reviewed and confirmed by you.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  Container(
                    padding: const EdgeInsets.all(FreshlySpacing.s4),
                    decoration: BoxDecoration(
                      color: FreshlyColors.surface,
                      borderRadius: FreshlyRadii.insetRadius,
                      border: Border.all(
                        color: FreshlyColors.border,
                        width: FreshlyElevation.borderWidth,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FreshlyMetricText(
                          '100%',
                          fontSize: 32,
                          color: FreshlyColors.primary,
                        ),
                        const SizedBox(height: FreshlySpacing.s1),
                        Text(
                          'Every AI-extracted label stays a draft until confirmed by a household member.',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FreshlySpacing.s3),

            // Bento Capability Tile 2: Solid white with FreshlyDotMeter
            FreshlyCard(
              variant: FreshlyCardVariant.solid,
              borderRadius: FreshlyRadii.heroRadius,
              padding: const EdgeInsets.all(FreshlySpacing.s5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const FreshlyEyebrow('Expiry Signals'),
                      const Spacer(),
                      const Icon(
                        Icons.schedule_outlined,
                        color: FreshlyColors.primary,
                        size: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: FreshlySpacing.s3),
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      FreshlyMetricText('5'),
                      SizedBox(width: FreshlySpacing.s3),
                      FreshlyDotMeter(
                        total: 5,
                        active: 5,
                        activeColor: FreshlyColors.primary,
                        semanticLabel: '5 deterministic priority tiers',
                      ),
                    ],
                  ),
                  const SizedBox(height: FreshlySpacing.s2),
                  Text(
                    'Transparent priority signals',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: FreshlySpacing.s1),
                  Text(
                    'See whether priority comes from a package date, shelf-life rule, or remains Unknown.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: FreshlySpacing.s3),

            // Bento Capability Tile 3: Dark Ink target summary card
            FreshlyCard(
              variant: FreshlyCardVariant.ink,
              borderRadius: FreshlyRadii.heroRadius,
              padding: const EdgeInsets.all(FreshlySpacing.s5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      FreshlyEyebrow(
                        'Offline-First Inventory',
                        color: FreshlyColors.inkSecondary,
                      ),
                      Spacer(),
                      Icon(
                        Icons.inventory_2_outlined,
                        color: FreshlyColors.accent,
                        size: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: FreshlySpacing.s3),
                  Text(
                    'Zero surprise spoilage',
                    style: textTheme.titleLarge?.copyWith(
                      color: FreshlyColors.surface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: FreshlySpacing.s1),
                  Text(
                    'Add items manually anytime and log consumption or waste even without a connection.',
                    style: textTheme.bodySmall?.copyWith(
                      color: FreshlyColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  Wrap(
                    spacing: FreshlySpacing.s2,
                    runSpacing: FreshlySpacing.s2,
                    children: const [
                      _InkZoneChip(label: 'Fridge'),
                      _InkZoneChip(label: 'Freezer'),
                      _InkZoneChip(label: 'Pantry'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: FreshlySpacing.s5),

            const FreshlyDisclaimerNote(
              text:
                  'Freshly supports household consumption decisions and waste reduction. It does not certify food safety.',
            ),
          ],
        ),
      ),
    );
  }
}

class _InkZoneChip extends StatelessWidget {
  const _InkZoneChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FreshlySpacing.s3,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: FreshlyRadii.pillRadius,
        border: Border.all(
          color: FreshlyColors.inkBorder,
          width: FreshlyElevation.borderWidth,
        ),
      ),
      child: Text(
        label,
        style: FreshlyTypography.mono(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: FreshlyColors.surface,
        ),
      ),
    );
  }
}
