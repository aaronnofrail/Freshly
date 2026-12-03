import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import 'auth_provider.dart';

/// Account registration screen.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    ref.read(authProvider.notifier).clearError();
    final registered = await ref.read(authProvider.notifier).register(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          displayName: _nameController.text.trim(),
        );
    if (registered && mounted) context.go('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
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
              onBack: () => context.go('/'),
              backTooltip: 'Back to welcome',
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
                      'Create Account',
                      color: FreshlyColors.primary,
                    ),
                    const SizedBox(height: FreshlySpacing.s2),
                    Text(
                      'Start your household',
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: FreshlySpacing.s2),
                    Text(
                      'Create a Freshly account to track food inventory and collaborate with your household.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: FreshlyColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: FreshlySpacing.s6),
                    if (authState.errorMessage != null) ...[
                      FreshlyCard(
                        backgroundColor: FreshlyColors.errorSurface,
                        borderColor: FreshlyColors.errorBorder,
                        boxShadow: const [],
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: FreshlyColors.error,
                            ),
                            const SizedBox(width: FreshlySpacing.s3),
                            Expanded(
                              child: Text(
                                authState.errorMessage!,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: FreshlyColors.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: FreshlySpacing.s4),
                    ],
                    TextFormField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      decoration: const InputDecoration(
                        labelText: 'Display Name',
                        hintText: 'Arundaffa Nahara',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().length < 2) {
                          return 'Enter your name (at least 2 characters).';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: FreshlySpacing.s4),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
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
                    const SizedBox(height: FreshlySpacing.s4),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        labelText: 'Password',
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
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Confirm Password',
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
                      label: 'Create Account',
                      variant: FreshlyButtonVariant.highlight,
                      trailingArrow: true,
                      expanded: true,
                      isLoading: authState.isSubmitting,
                      onPressed: authState.isSubmitting ? null : _submit,
                    ),
                    const SizedBox(height: FreshlySpacing.s4),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: FreshlySpacing.s1,
                      children: [
                        Text(
                          'Already have an account?',
                          style: textTheme.bodyMedium,
                        ),
                        TextButton(
                          onPressed: authState.isSubmitting
                              ? null
                              : () => context.go('/login'),
                          child: const Text('Sign In'),
                        ),
                      ],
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
