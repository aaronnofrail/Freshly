import 'package:flutter/material.dart';

import '../../core/theme/freshly_tokens.dart';

class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({
    super.key,
    this.onBack,
    this.backTooltip = 'Back',
  });

  final VoidCallback? onBack;
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        if (onBack != null)
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: onBack,
            tooltip: backTooltip,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: FreshlyColors.primary,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.eco_rounded,
            color: FreshlyColors.textOnPrimary,
            size: 22,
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
      ],
    );
  }
}
