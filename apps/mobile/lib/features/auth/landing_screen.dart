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
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(FreshlySpacing.s6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: FreshlySpacing.s6),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: FreshlyColors.primary,
                      borderRadius: FreshlyRadii.controlRadius,
                    ),
                    child: const Icon(
                      Icons.eco_outlined,
                      color: FreshlyColors.textOnPrimary,
                    ),
                  ),
                  const SizedBox(width: FreshlySpacing.s3),
                  Text('Freshly', style: textTheme.headlineMedium),
                ],
              ),
              const SizedBox(height: FreshlySpacing.s6),
              Text(
                'Keep household food fresh, visible, and used on time.',
                style: textTheme.displaySmall,
              ),
              const SizedBox(height: FreshlySpacing.s3),
              Text(
                'Track kitchen inventory across fridge, freezer, and pantry, understand package dates vs. shelf-life estimates, and cut preventable waste together.',
                style: textTheme.bodyLarge?.copyWith(
                  color: FreshlyColors.textSecondary,
                ),
              ),
              const SizedBox(height: FreshlySpacing.s6),
              const _CapabilityTile(
                icon: Icons.inventory_2_outlined,
                title: 'Offline-first household inventory',
                description:
                    'Add items manually anytime and log consumption or waste even without a connection.',
              ),
              const SizedBox(height: FreshlySpacing.s3),
              const _CapabilityTile(
                icon: Icons.document_scanner_outlined,
                title: 'AI scan with human confirmation',
                description:
                    'Extract candidate names and package dates from labels — always reviewed and confirmed by you.',
              ),
              const SizedBox(height: FreshlySpacing.s3),
              const _CapabilityTile(
                icon: Icons.schedule_outlined,
                title: 'Transparent priority signals',
                description:
                    'See whether priority comes from a package date, shelf-life rule, or remains Unknown.',
              ),
              const SizedBox(height: FreshlySpacing.s5),
              const FreshlyDisclaimerNote(
                text:
                    'Freshly supports household consumption decisions and waste reduction. It does not certify food safety.',
              ),
              const SizedBox(height: FreshlySpacing.s6),
              ElevatedButton(
                onPressed: () => context.go('/register'),
                child: const Text('Create Account'),
              ),
              const SizedBox(height: FreshlySpacing.s3),
              OutlinedButton(
                onPressed: () => context.go('/login'),
                child: const Text('Sign In'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CapabilityTile extends StatelessWidget {
  const _CapabilityTile({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return FreshlyCard(
      padding: const EdgeInsets.all(FreshlySpacing.s4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: FreshlyColors.primaryLight,
              borderRadius: FreshlyRadii.controlSmRadius,
            ),
            child: Icon(icon, color: FreshlyColors.primary, size: 20),
          ),
          const SizedBox(width: FreshlySpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(description, style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
