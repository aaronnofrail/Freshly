import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import 'auth_brand_header.dart';
import 'auth_labeled_field.dart';
import 'auth_provider.dart';

/// Account registration screen.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({
    super.key,
    this.initialDisplayName,
    this.initialEmail,
    this.initialPassword,
  });

  final String? initialDisplayName;
  final String? initialEmail;
  final String? initialPassword;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.initialDisplayName ?? '',
  );
  late final _emailController = TextEditingController(
    text: widget.initialEmail ?? '',
  );
  late final _passwordController = TextEditingController(
    text: widget.initialPassword ?? '',
  );
  late final _confirmController = TextEditingController(
    text: widget.initialPassword ?? '',
  );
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
          FreshlySpacing.s6,
          FreshlySpacing.s4,
          FreshlySpacing.s6,
          FreshlySpacing.s6,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthBrandHeader(
                  onBack: () => context.go('/login'),
                  backTooltip: 'Back to sign in',
                ),
                const SizedBox(height: FreshlySpacing.s4),
                Text(
                  'Create your account',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s2),
                Text(
                  'Set up your Freshly account.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: FreshlyColors.textSecondary,
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s3),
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
                        label: 'Full name',
                        child: TextFormField(
                          controller: _nameController,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [AutofillHints.name],
                          decoration: const InputDecoration(),
                          validator: (value) {
                            if (value == null || value.trim().length < 2) {
                              return 'Enter your name (at least 2 characters).';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: FreshlySpacing.s2),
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
                      const SizedBox(height: FreshlySpacing.s2),
                      AuthLabeledField(
                        label: 'Password',
                        child: TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: InputDecoration(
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
                      ),
                      const SizedBox(height: FreshlySpacing.s2),
                      AuthLabeledField(
                        label: 'Confirm password',
                        child: TextFormField(
                          controller: _confirmController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.newPassword],
                          onFieldSubmitted: (_) => _submit(),
                          decoration: const InputDecoration(),
                          validator: (value) {
                            if (value != _passwordController.text) {
                              return 'Passwords do not match.';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: FreshlySpacing.s3),
                      SizedBox(
                        width: double.infinity,
                        height: FreshlySpacing.s12,
                        child: FilledButton(
                          key: const ValueKey('register-submit'),
                          style: FilledButton.styleFrom(
                            backgroundColor: FreshlyColors.accent,
                            foregroundColor: FreshlyColors.ink,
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
                                    color: FreshlyColors.ink,
                                  ),
                                ),
                                const SizedBox(width: FreshlySpacing.s2),
                              ],
                              const Text('Create account'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s2),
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
                      child: const Text('Sign in'),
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
