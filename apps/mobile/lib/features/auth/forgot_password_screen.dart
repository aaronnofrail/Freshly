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
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot Password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(FreshlySpacing.s6),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Reset your password', style: textTheme.headlineMedium),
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
                        OutlinedButton(
                          onPressed: () => context.push('/reset-password'),
                          child: const Text('Enter Reset Token'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                ],
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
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
                ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: FreshlyColors.textOnPrimary,
                          ),
                        )
                      : const Text('Send Reset Instructions'),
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
      ),
    );
  }
}
