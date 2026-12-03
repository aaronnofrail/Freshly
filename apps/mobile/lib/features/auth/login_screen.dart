import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import 'auth_provider.dart';

/// Email/password sign-in screen.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    ref.read(authProvider.notifier).clearError();
    final signedIn = await ref.read(authProvider.notifier).login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
    if (signedIn && mounted) context.go('/dashboard');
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
                      'Sign In',
                      color: FreshlyColors.primary,
                    ),
                    const SizedBox(height: FreshlySpacing.s2),
                    Text('Welcome back', style: textTheme.headlineMedium),
                    const SizedBox(height: FreshlySpacing.s2),
                    Text(
                      'Sign in to manage your household inventory and freshness alerts.',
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
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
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
                        if (value == null || value.isEmpty) {
                          return 'Enter your password.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: FreshlySpacing.s2),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: authState.isSubmitting
                            ? null
                            : () => context.push('/forgot-password'),
                        child: const Text('Forgot password?'),
                      ),
                    ),
                    const SizedBox(height: FreshlySpacing.s4),
                    FreshlyPillButton(
                      label: 'Sign In',
                      variant: FreshlyButtonVariant.primary,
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
                          'New to Freshly?',
                          style: textTheme.bodyMedium,
                        ),
                        TextButton(
                          onPressed: authState.isSubmitting
                              ? null
                              : () => context.go('/register'),
                          child: const Text('Create an account'),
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
