import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import 'auth_brand_header.dart';
import 'auth_labeled_field.dart';
import 'auth_provider.dart';

/// Email/password sign-in screen.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.initialEmail,
    this.initialPassword,
  });

  final String? initialEmail;
  final String? initialPassword;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.initialEmail ?? '',
  );
  late final _passwordController = TextEditingController(
    text: widget.initialPassword ?? '',
  );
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
          FreshlySpacing.s6,
          FreshlySpacing.s5,
          FreshlySpacing.s6,
          FreshlySpacing.s8,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthBrandHeader(),
                const SizedBox(height: FreshlySpacing.s8),
                Text(
                  'Welcome back',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s2),
                Text(
                  'Sign in to pick up where you left off.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: FreshlyColors.textSecondary,
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s6),
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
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
                      AuthLabeledField(
                        label: 'Email',
                        child: TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(),
                          validator: (value) {
                            final v = value?.trim() ?? '';
                            if (v.isEmpty || !v.contains('@')) {
                              return 'Enter a valid email address.';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: FreshlySpacing.s4),
                      AuthLabeledField(
                        label: 'Password',
                        child: TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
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
                      ),
                      const SizedBox(height: FreshlySpacing.s1),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: authState.isSubmitting
                              ? null
                              : () => context.push('/forgot-password'),
                          child: const Text('Forgot password?'),
                        ),
                      ),
                      const SizedBox(height: FreshlySpacing.s3),
                      SizedBox(
                        width: double.infinity,
                        height: FreshlySpacing.s12,
                        child: FilledButton(
                          key: const ValueKey('login-submit'),
                          style: FilledButton.styleFrom(
                            shape: const RoundedRectangleBorder(
                              borderRadius: FreshlyRadii.controlRadius,
                            ),
                          ),
                          onPressed: authState.isSubmitting ? null : _submit,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (authState.isSubmitting) ...[
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: FreshlyColors.textOnPrimary,
                                  ),
                                ),
                                const SizedBox(width: FreshlySpacing.s2),
                              ],
                              const Text('Sign In'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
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
                      child: const Text('Create account'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
