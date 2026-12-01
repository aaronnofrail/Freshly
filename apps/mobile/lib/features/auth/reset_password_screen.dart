import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers/core_providers.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';

/// Password reset completion screen (`/reset-password`).
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, this.initialToken});

  final String? initialToken;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tokenController;
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tokenController = TextEditingController(text: widget.initialToken ?? '');
  }

  @override
  void dispose() {
    _tokenController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final msg = await ref.read(authRepositoryProvider).resetPassword(
            token: _tokenController.text.trim(),
            newPassword: _passwordController.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
      context.go('/login');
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
              backTooltip: 'Back',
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
                      'Reset Password',
                      color: FreshlyColors.primary,
                    ),
                    const SizedBox(height: FreshlySpacing.s2),
                    Text(
                      'Set a new password',
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: FreshlySpacing.s2),
                    Text(
                      'Enter the reset token from your email and choose a new password.',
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
                    TextFormField(
                      controller: _tokenController,
                      decoration: const InputDecoration(
                        labelText: 'Reset Token',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter your reset token.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: FreshlySpacing.s4),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        labelText: 'New Password',
                        helperText: 'Minimum 8 characters',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          onPressed: () {
                            setState(
                              () => _obscurePassword = !_obscurePassword,
                            );
                          },
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.length < 8) {
                          return 'Password must be at least 8 characters.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: FreshlySpacing.s4),
                    TextFormField(
                      controller: _confirmController,
                      obscureText: _obscurePassword,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: const InputDecoration(
                        labelText: 'Confirm New Password',
                      ),
                      validator: (value) {
                        if (value != _passwordController.text) {
                          return 'Passwords do not match.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: FreshlySpacing.s6),
                    FreshlyPillButton(
                      label: 'Update Password',
                      variant: FreshlyButtonVariant.primary,
                      trailingArrow: true,
                      expanded: true,
                      isLoading: _submitting,
                      onPressed: _submitting ? null : _submit,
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
