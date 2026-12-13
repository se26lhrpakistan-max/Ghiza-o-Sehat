import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../services/device_auth_throttle.dart';
import '../widgets/google_sign_in_button.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.auth,
    required this.onRegistered,
    required this.onSignInTap,
  });

  final AuthService auth;
  final ValueChanged<SignUpOutcome> onRegistered;
  final VoidCallback onSignInTap;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  String _preferredLanguage = 'en';
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _busy = false;
  String? _error;
  Timer? _lockoutTimer;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static const _languageOptions = <String, String>{
    'en': 'English',
    'ur': 'اردو (Urdu)',
    'roman_ur': 'Roman Urdu',
  };

  @override
  void initState() {
    super.initState();
    _syncLockout();
  }

  void _syncLockout() {
    final rem = DeviceAuthThrottle.instance.remainingLockout();
    _lockoutTimer?.cancel();
    if (rem != null) {
      _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final next = DeviceAuthThrottle.instance.remainingLockout();
        setState(() {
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
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final activeLock = DeviceAuthThrottle.instance.remainingLockout();
    if (activeLock != null) {
      setState(
        () => _error = context.l10n.deviceLockedMessage(
          DeviceAuthThrottle.formatRemaining(activeLock),
        ),
      );
      _syncLockout();
      return;
    }

    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      final outcome = await widget.auth.signUp(
        displayName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        preferredLanguage: _preferredLanguage,
      );
      DeviceAuthThrottle.instance.reset();
      if (mounted) widget.onRegistered(outcome);
    } catch (error) {
      final locked = DeviceAuthThrottle.instance.recordFailure();
      if (mounted) {
        if (locked != null) {
          setState(
            () => _error = context.l10n.deviceLockedMessage(
              DeviceAuthThrottle.formatRemaining(locked),
            ),
          );
          _syncLockout();
        } else {
          setState(
            () => _error = error is AuthFailure
                ? error.message
                : context.l10n.registerFailed,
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
              : context.l10n.registerFailed,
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

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppLanguageSwitcherChips(),
                    const SizedBox(height: 16),
                    Center(
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.person_add_alt_1_rounded,
                          size: 32,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      s.createYourAccount,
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
                    const SizedBox(height: 24),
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
                            if (_error != null) ...[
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
                                        _error!,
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
                              key: const Key('registerNameField'),
                              controller: _nameController,
                              enabled: !_busy,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.name],
                              decoration: InputDecoration(
                                labelText: s.displayName,
                                hintText: s.displayNameHint,
                                prefixIcon: const Icon(Icons.person_outline),
                                border: const OutlineInputBorder(),
                              ),
                              validator: (value) {
                                final trimmed = value?.trim() ?? '';
                                if (trimmed.isEmpty) {
                                  return s.enterDisplayNameError;
                                }
                                if (trimmed.length > 120) {
                                  return s.displayNameTooLong;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              key: const Key('registerEmailField'),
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
                            DropdownButtonFormField<String>(
                              key: const Key('registerLanguageDropdown'),
                              initialValue: _preferredLanguage,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: s.preferredLanguage,
                                prefixIcon: const Icon(Icons.translate_outlined),
                                border: const OutlineInputBorder(),
                              ),
                              items: _languageOptions.entries
                                  .map(
                                    (entry) => DropdownMenuItem<String>(
                                      value: entry.key,
                                      child: Text(entry.value),
                                    ),
                                  )
                                  .toList(),
                              onChanged: _busy
                                  ? null
                                  : (value) {
                                      if (value != null) {
                                        setState(
                                          () => _preferredLanguage = value,
                                        );
                                        context.setAppLanguage(
                                          AppLanguage.fromCode(value),
                                        );
                                      }
                                    },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              key: const Key('registerPasswordField'),
                              controller: _passwordController,
                              enabled: !_busy,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.newPassword],
                              decoration: InputDecoration(
                                labelText: s.password,
                                helperText: s.minEightChars,
                                prefixIcon: const Icon(Icons.lock_outline),
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  key: const Key('toggleRegisterPassword'),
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
                                  return s.enterAPasswordError;
                                }
                                if (value.length < 8) {
                                  return s.passwordLengthError;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              key: const Key('registerConfirmPasswordField'),
                              controller: _confirmPasswordController,
                              enabled: !_busy,
                              obscureText: _obscureConfirm,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                labelText: s.confirmPassword,
                                prefixIcon: const Icon(
                                  Icons.verified_user_outlined,
                                ),
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  key: const Key('toggleRegisterConfirm'),
                                  tooltip: _obscureConfirm
                                      ? s.showPassword
                                      : s.hidePassword,
                                  icon: Icon(
                                    _obscureConfirm
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return s.confirmPasswordError;
                                }
                                if (value != _passwordController.text) {
                                  return s.passwordsDoNotMatch;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 24),
                            FilledButton(
                              key: const Key('registerSubmitButton'),
                              onPressed: _busy ? null : _submit,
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
                                  : Text(s.createAccount),
                            ),
                            const SizedBox(height: 14),
                            AuthOrDivider(label: s.orDivider),
                            const SizedBox(height: 14),
                            GoogleSignInButton(
                              key: const Key('continueWithGoogleRegisterButton'),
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
                          s.alreadyHaveAccount,
                          style: theme.textTheme.bodyMedium,
                        ),
                        TextButton(
                          key: const Key('goToLoginButton'),
                          onPressed: _busy ? null : widget.onSignInTap,
                          child: Text(s.signIn),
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
