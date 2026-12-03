import 'package:flutter/material.dart';

import '../theme/freshly_motion.dart';
import '../theme/freshly_tokens.dart';

Future<T?> showFreshlyPopDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final theme = Theme.of(context);
  final disableAnimations = MediaQuery.of(context).disableAnimations;

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: theme.colorScheme.scrim.withValues(alpha: 0.32),
    transitionDuration:
        disableAnimations ? Duration.zero : FreshlyMotion.dialogDuration,
    pageBuilder: (dialogContext, animation, secondaryAnimation) => Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FreshlySpacing.s5),
        child: builder(dialogContext),
      ),
    ),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      if (disableAnimations) return child;

      final scale = Tween<double>(
        begin: FreshlyMotion.dialogScaleBegin,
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
        child: ScaleTransition(scale: scale, child: child),
      );
    },
  );
}
