import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/validators/form_validators.dart';
import '../../core/widgets/vita_button.dart';
import '../../core/widgets/vita_card.dart';
import '../../core/widgets/vita_text_field.dart';
import '../../providers/app_providers.dart';

/// Authentication entry screen with email/password login and password reset.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _submitted = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_submitted) {
      setState(() => _submitted = true);
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (FormValidators.email(_emailController.text) != null) {
        _emailFocus.requestFocus();
      } else {
        _passwordFocus.requestFocus();
      }
      return;
    }
    FocusScope.of(context).unfocus();

    final ok = await ref.read(authNotifierProvider.notifier).login(
          email: _emailController.text,
          password: _passwordController.text,
        );

    if (!mounted) return;
    if (!ok) {
      final error = ref.read(authNotifierProvider).error;
      _showSnackBar(
        error?.toString() ?? 'Unable to sign in right now. Please try again.',
        isError: true,
      );
    }
  }

  Future<void> _openForgotPasswordDialog() async {
    final resetFormKey = GlobalKey<FormState>();
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        var sending = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Reset password'),
              content: Form(
                key: resetFormKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: VitaTextField(
                  label: 'Email',
                  controller: resetEmailController,
                  hintText: 'you@example.com',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.email_outlined,
                  validator: FormValidators.email,
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      sending ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                VitaButton(
                  label: 'Send reset link',
                  fullWidth: false,
                  isLoading: sending,
                  onPressed: () async {
                    if (!(resetFormKey.currentState?.validate() ?? false)) {
                      return;
                    }
                    setDialogState(() => sending = true);
                    final ok = await ref
                        .read(authNotifierProvider.notifier)
                        .sendPasswordReset(resetEmailController.text);
                    if (!dialogContext.mounted) return;
                    Navigator.of(dialogContext).pop(ok);
                  },
                ),
              ],
            );
          },
        );
      },
    );

    resetEmailController.dispose();
    if (!mounted || sent == null) return;

    if (sent) {
      _showSnackBar('Password reset email sent. Check your inbox.');
    } else {
      final error = ref.read(authNotifierProvider).error;
      _showSnackBar(
        error?.toString() ?? 'Unable to send password reset email.',
        isError: true,
      );
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final colors = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? colors.error : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final authState = ref.watch(authNotifierProvider);
    final isLoading = authState.isLoading;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.pagePadding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Semantics(
                      label: 'DailyVita logo',
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.primary,
                            width: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppConstants.appName,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppConstants.tagline,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  VitaCard(
                    padding: const EdgeInsets.all(24),
                    child: AutofillGroup(
                      child: Form(
                        key: _formKey,
                        autovalidateMode: _submitted
                            ? AutovalidateMode.onUserInteraction
                            : AutovalidateMode.disabled,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            VitaTextField(
                              label: 'Email',
                              controller: _emailController,
                              focusNode: _emailFocus,
                              hintText: 'you@example.com',
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              prefixIcon: Icons.email_outlined,
                              enabled: !isLoading,
                              onFieldSubmitted: (_) =>
                                  _passwordFocus.requestFocus(),
                              validator: FormValidators.email,
                            ),
                            const SizedBox(height: 16),
                            VitaTextField(
                              label: 'Password',
                              controller: _passwordController,
                              focusNode: _passwordFocus,
                              hintText: 'Enter your password',
                              isPassword: true,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              prefixIcon: Icons.lock_outline,
                              enabled: !isLoading,
                              onFieldSubmitted: (_) => _submit(),
                              validator: (value) => FormValidators.requiredField(
                                value,
                                label: 'Password',
                              ),
                            ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed:
                                  isLoading ? null : _openForgotPasswordDialog,
                              child: const Text('Forgot password?'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          VitaButton(
                            label: 'Log in',
                            isLoading: isLoading,
                            onPressed: _submit,
                          ),
                        ],
                      ),
                    ),
                  ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed:
                          isLoading ? null : () => context.go('/register'),
                      child: const Text('New here? Create account'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
