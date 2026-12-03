import 'package:flutter/material.dart';

import '../../core/theme/freshly_tokens.dart';

class AuthLabeledField extends StatelessWidget {
  const AuthLabeledField({
    required this.label,
    required this.child,
    super.key,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          color: FreshlyColors.textSecondary,
          fontWeight: FontWeight.w500,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: FreshlySpacing.s4),
          child: ExcludeSemantics(
            child: Text(label, style: labelStyle),
          ),
        ),
        const SizedBox(height: FreshlySpacing.s1),
        Semantics(label: label, child: child),
      ],
    );
  }
}
