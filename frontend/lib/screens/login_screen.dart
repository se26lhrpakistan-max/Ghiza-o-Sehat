import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../services/device_auth_throttle.dart';
import '../widgets/google_sign_in_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.auth,
    required this.onSignedIn,
    required this.onCreateAccountTap,
    this.infoMessage,
  });

  final AuthService auth;
  final ValueChanged<AppUser> onSignedIn;
  final VoidCallback onCreateAccountTap;
  final String? infoMessage;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _busy = false;
  String? _error;
  Timer? _lockoutTimer;
  Duration? _lockoutRemaining;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    _syncLockout();
  }

  void _syncLockout() {
    final rem = DeviceAuthThrottle.instance.remainingLockout();
    _lockoutRemaining = rem;
    _lockoutTimer?.cancel();
    if (rem != null) {
      _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final next = DeviceAuthThrottle.instance.remainingLockout();
        setState(() {
          _lockoutRemaining = next;
          if (next == null) {
            _lockoutTimer?.cancel();
            _error = null;
          } else {
            _error = context.l10n.deviceLockedMessage(
              DeviceAuthThrottle.formatRemaining(next),
            );
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _openForgotPassword() async {
    FocusScope.of(context).unfocus();
    final updatedUser = await showDialog<AppUser?>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(
        auth: widget.auth,
        initialEmail: _emailController.text.trim(),
      ),
    );
    if (!mounted) return;
    if (updatedUser != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.passwordUpdatedSuccess)),
      );
      widget.onSignedIn(updatedUser);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final activeLock = DeviceAuthThrottle.instance.remainingLockout();
    if (activeLock != null) {
      setState(() {
        _lockoutRemaining = activeLock;
        _error = context.l10n.deviceLockedMessage(
          DeviceAuthThrottle.formatRemaining(activeLock),
        );
      });
      _syncLockout();
      return;
    }

    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      final user = await widget.auth.signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      DeviceAuthThrottle.instance.reset();
      if (mounted) widget.onSignedIn(user);
    } catch (error) {
      final locked = DeviceAuthThrottle.instance.recordFailure();
      if (mounted) {
        if (locked != null) {
          setState(() {
            _lockoutRemaining = locked;
            _error = context.l10n.deviceLockedMessage(
              DeviceAuthThrottle.formatRemaining(locked),
            );
          });
          _syncLockout();
        } else {
          setState(
            () => _error = error is AuthFailure
                ? error.message
                : context.l10n.signInFailed,
          );
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await widget.auth.signInWithGoogle();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AuthFailure
              ? error.message
              : context.l10n.signInFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;
    final activeLock = _lockoutRemaining;
    final displayError = activeLock != null
        ? s.deviceLockedMessage(DeviceAuthThrottle.formatRemaining(activeLock))
        : _error;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppLanguageSwitcherChips(),
                    const SizedBox(height: 16),
                    // Brand badge
                    Center(
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.restaurant_menu_rounded,
                          size: 34,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      s.appTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.appTagline,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              s.welcomeBack,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.loginSubtitle,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (!widget.auth.isConfigured) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: colors.secondaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      size: 20,
                                      color: colors.onSecondaryContainer,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        s.supabaseConfigBanner,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color:
                                                  colors.onSecondaryContainer,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (widget.infoMessage != null &&
                                displayError == null) ...[
                              Container(
                                key: const Key('authInfoBanner'),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.mark_email_read_outlined,
                                      size: 20,
                                      color: colors.onPrimaryContainer,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        widget.infoMessage!,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: colors.onPrimaryContainer,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (displayError != null) ...[
                              Container(
                                key: const Key('authError'),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: colors.errorContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      size: 20,
                                      color: colors.onErrorContainer,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        displayError,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: colors.onErrorContainer,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            TextFormField(
                              key: const Key('loginEmailField'),
                              controller: _emailController,
                              enabled: !_busy,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              decoration: InputDecoration(
                                labelText: s.emailAddress,
                                hintText: 'name@example.com',
                                prefixIcon: const Icon(Icons.email_outlined),
                                border: const OutlineInputBorder(),
                              ),
                              validator: (value) {
                                final trimmed = value?.trim() ?? '';
                                if (trimmed.isEmpty) {
                                  return s.enterEmailError;
                                }
                                if (!_emailPattern.hasMatch(trimmed)) {
                                  return s.validEmailError;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              key: const Key('loginPasswordField'),
                              controller: _passwordController,
                              enabled: !_busy,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              onFieldSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                labelText: s.password,
                                prefixIcon: const Icon(Icons.lock_outline),
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  key: const Key('toggleLoginPassword'),
                                  tooltip: _obscurePassword
                                      ? s.showPassword
                                      : s.hidePassword,
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return s.enterPasswordError;
                                }
                                return null;
                              },
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton(
                                key: const Key('forgotPasswordButton'),
                                onPressed: _busy ? null : _openForgotPassword,
                                child: Text(s.forgotPassword),
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              key: const Key('loginSubmitButton'),
                              onPressed: (_busy || activeLock != null) ? null : _submit,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              child: _busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(s.signIn),
                            ),
                            const SizedBox(height: 14),
                            AuthOrDivider(label: s.orDivider),
                            const SizedBox(height: 14),
                            GoogleSignInButton(
                              key: const Key('continueWithGoogleLoginButton'),
                              label: s.continueWithGoogle,
                              loading: _busy,
                              onPressed: _busy ? null : _signInWithGoogle,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          s.dontHaveAccount,
                          style: theme.textTheme.bodyMedium,
                        ),
                        TextButton(
                          key: const Key('goToRegisterButton'),
                          onPressed: _busy ? null : widget.onCreateAccountTap,
                          child: Text(s.createAccount),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({
    required this.auth,
    this.initialEmail = '',
  });

  final AuthService auth;
  final String initialEmail;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController =
      TextEditingController(text: widget.initialEmail);
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool _codeSent = false;
  bool _busy = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    setState(() {
      _error = null;
      _info = null;
    });
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _error = context.l10n.enterEmailError);
      return;
    }
    if (!_emailPattern.hasMatch(email)) {
      setState(() => _error = context.l10n.validEmailError);
      return;
    }

    setState(() => _busy = true);
    try {
      await widget.auth.sendPasswordReset(email: email);
      if (mounted) {
        setState(() {
          _codeSent = true;
          _info = context.l10n.resetEmailSent;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AuthFailure
              ? error.message
              : 'Could not send reset email. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      final user = await widget.auth.verifyRecoveryAndResetPassword(
        email: _emailController.text.trim(),
        token: _otpController.text.trim(),
        newPassword: _newPasswordController.text,
      );
      if (mounted) {
        Navigator.of(context).pop(user);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AuthFailure
              ? error.message
              : 'Could not update password. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = context.l10n;

    return AlertDialog(
      title: Text(s.resetPasswordTitle),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 360,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.resetPasswordSubtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                if (_info != null) ...[
                  Container(
                    key: const Key('resetInfoBanner'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _info!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_error != null) ...[
                  Container(
                    key: const Key('resetErrorBanner'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onErrorContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  key: const Key('resetEmailField'),
                  controller: _emailController,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: s.emailAddress,
                    prefixIcon: const Icon(Icons.email_outlined),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) return s.enterEmailError;
                    if (!_emailPattern.hasMatch(trimmed)) return s.validEmailError;
                    return null;
                  },
                ),
                if (!_codeSent) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      key: const Key('alreadyHaveCodeButton'),
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _codeSent = true;
                                _error = null;
                              }),
                      child: Text(s.alreadyHaveResetCode),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('resetOtpField'),
                    controller: _otpController,
                    enabled: !_busy,
                    decoration: InputDecoration(
                      labelText: s.recoveryCodeLabel,
                      hintText: s.recoveryCodeHint,
                      helperText: s.recoveryCodeHelper,
                      helperMaxLines: 2,
                      prefixIcon: const Icon(Icons.key_outlined),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return s.enterRecoveryCodeError;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('resetNewPasswordField'),
                    controller: _newPasswordController,
                    enabled: !_busy,
                    obscureText: _obscureNew,
                    decoration: InputDecoration(
                      labelText: s.newPasswordLabel,
                      helperText: s.minEightChars,
                      prefixIcon: const Icon(Icons.lock_reset_rounded),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscureNew = !_obscureNew),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return s.enterAPasswordError;
                      }
                      if (value.length < 8) {
                        return s.passwordLengthError;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('resetConfirmPasswordField'),
                    controller: _confirmPasswordController,
                    enabled: !_busy,
                    obscureText: _obscureConfirm,
                    decoration: InputDecoration(
                      labelText: s.confirmPassword,
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return s.confirmPasswordError;
                      }
                      if (value != _newPasswordController.text) {
                        return s.passwordsDoNotMatch;
                      }
                      return null;
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(s.cancel),
        ),
        if (!_codeSent)
          FilledButton(
            key: const Key('sendResetEmailButton'),
            onPressed: _busy ? null : _sendResetEmail,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(s.sendResetEmail),
          )
        else ...[
          TextButton(
            onPressed: _busy ? null : _sendResetEmail,
            child: Text(s.resendEmail),
          ),
          FilledButton(
            key: const Key('confirmResetPasswordButton'),
            onPressed: _busy ? null : _resetPassword,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(s.updatePassword),
          ),
        ],
      ],
    );
  }
}
