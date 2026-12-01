import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers/core_providers.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';

/// Password recovery request screen (`/forgot-password`).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _submitting = false;
  String? _error;
  String? _confirmation;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
      _confirmation = null;
    });
    try {
      final msg = await ref
          .read(authRepositoryProvider)
          .forgotPassword(email: _emailController.text.trim());
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _confirmation = msg;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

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
            _AuthPillHeader(
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/login'),
              backTooltip: 'Back to sign in',
            ),
            const SizedBox(height: FreshlySpacing.s5),
            FreshlyCard(
              variant: FreshlyCardVariant.solid,
              borderRadius: FreshlyRadii.heroRadius,
              padding: const EdgeInsets.all(FreshlySpacing.s5),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FreshlyEyebrow(
                      'Forgot Password',
                      color: FreshlyColors.primary,
                    ),
                    const SizedBox(height: FreshlySpacing.s2),
                    Text(
                      'Reset your password',
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: FreshlySpacing.s2),
                    Text(
                      'Enter the email associated with your account and we will send reset instructions.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: FreshlyColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: FreshlySpacing.s6),
                    if (_error != null) ...[
                      FreshlyCard(
                        backgroundColor: FreshlyColors.errorSurface,
                        borderColor: FreshlyColors.errorBorder,
                        boxShadow: const [],
                        child: Text(
                          _error!,
                          style: textTheme.bodyMedium?.copyWith(
                            color: FreshlyColors.error,
                          ),
                        ),
                      ),
                      const SizedBox(height: FreshlySpacing.s4),
                    ],
                    if (_confirmation != null) ...[
                      FreshlyCard(
                        backgroundColor: FreshlyColors.successSurface,
                        borderColor: FreshlyColors.successBorder,
                        boxShadow: const [],
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _confirmation!,
                              style: textTheme.bodyMedium?.copyWith(
                                color: FreshlyColors.success,
                              ),
                            ),
                            const SizedBox(height: FreshlySpacing.s3),
                            FreshlyPillButton(
                              label: 'Enter Reset Token',
                              variant: FreshlyButtonVariant.secondary,
                              compact: true,
                              onPressed: () => context.push('/reset-password'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: FreshlySpacing.s4),
                    ],
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        hintText: 'you@example.com',
                      ),
                      validator: (value) {
                        final v = value?.trim() ?? '';
                        if (v.isEmpty || !v.contains('@')) {
                          return 'Enter a valid email address.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: FreshlySpacing.s5),
                    FreshlyPillButton(
                      label: 'Send Reset Instructions',
                      variant: FreshlyButtonVariant.primary,
                      trailingArrow: true,
                      expanded: true,
                      isLoading: _submitting,
                      onPressed: _submitting ? null : _submit,
                    ),
                    const SizedBox(height: FreshlySpacing.s3),
                    TextButton(
                      onPressed: () => context.push('/reset-password'),
                      child: const Text('Already have a reset token?'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthPillHeader extends StatelessWidget {
  const _AuthPillHeader({
    required this.onBack,
    required this.backTooltip,
  });

  final VoidCallback onBack;
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FreshlySpacing.s2,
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
          Tooltip(
            message: backTooltip,
            child: FreshlyPillButton(
              label: 'Back',
              icon: Icons.arrow_back,
              variant: FreshlyButtonVariant.secondary,
              compact: true,
              onPressed: onBack,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: FreshlySpacing.s3,
              vertical: 6,
            ),
            decoration: const BoxDecoration(
              color: FreshlyColors.primaryLight,
              borderRadius: FreshlyRadii.pillRadius,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.eco_outlined,
                  size: 16,
                  color: FreshlyColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'freshly.',
                  style: textTheme.titleSmall?.copyWith(
                    fontFamily: FreshlyTypography.displayFont,
                    fontWeight: FontWeight.w800,
                    color: FreshlyColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
