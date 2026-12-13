import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.displayName,
    this.preferredLanguage = 'en',
  });

  final String id;
  final String email;
  final String displayName;
  final String preferredLanguage;

  factory AppUser.fromSupabaseUser(sb.User user) {
    final meta = user.userMetadata ?? const <String, dynamic>{};
    final email = user.email ?? '';
    String? rawName;
    for (final key in const ['display_name', 'full_name', 'name']) {
      final candidate = (meta[key] as String?)?.trim();
      if (candidate != null && candidate.isNotEmpty) {
        rawName = candidate;
        break;
      }
    }
    final fallbackName = email.contains('@')
        ? email.split('@').first
        : 'User';
    final lang = (meta['preferred_language'] as String?)?.trim();
    return AppUser(
      id: user.id,
      email: email,
      displayName: rawName ?? fallbackName,
      preferredLanguage:
          (lang == 'ur' || lang == 'roman_ur' || lang == 'en') ? lang! : 'en',
    );
  }
}

class SignUpOutcome {
  const SignUpOutcome({
    this.user,
    required this.requiresEmailConfirmation,
  });

  final AppUser? user;
  final bool requiresEmailConfirmation;
}

abstract class AuthService {
  static const defaultSupabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ctidcjhbjrzqibcynbqo.supabase.co',
  );
  static const defaultSupabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_3vceBvJK8Pdgd5EHgQKOtA_rVY3O2Yq',
  );

  static const oauthRedirectUrl = 'io.ghizaosehat.app://login-callback';
  static const passwordResetRedirectUrl = 'io.ghizaosehat.app://reset-callback';

  bool get isConfigured;
  AppUser? get currentUser;
  Stream<AppUser?> get authStateChanges;
  Stream<bool> get passwordRecoveryEvents => const Stream<bool>.empty();

  Future<AppUser> signIn({
    required String email,
    required String password,
  });

  Future<void> signInWithGoogle();

  Future<SignUpOutcome> signUp({
    required String displayName,
    required String email,
    required String password,
    String preferredLanguage = 'en',
  });

  Future<void> sendPasswordReset({required String email});

  Future<AppUser> verifyRecoveryAndResetPassword({
    required String email,
    required String token,
    required String newPassword,
  });

  Future<void> updatePassword({required String newPassword});

  Future<void> signOut();
}

class SupabaseAuthService implements AuthService {
  SupabaseAuthService({sb.SupabaseClient? client})
    : _client = client ?? sb.Supabase.instance.client;

  final sb.SupabaseClient _client;

  @override
  bool get isConfigured => true;

  @override
  AppUser? get currentUser {
    final user = _client.auth.currentUser;
    return user == null ? null : AppUser.fromSupabaseUser(user);
  }

  @override
  Stream<AppUser?> get authStateChanges =>
      _client.auth.onAuthStateChange.map((event) {
        final user = event.session?.user;
        return user == null ? null : AppUser.fromSupabaseUser(user);
      });

  @override
  Stream<bool> get passwordRecoveryEvents => _client.auth.onAuthStateChange
      .where((event) => event.event == sb.AuthChangeEvent.passwordRecovery)
      .map((_) => true);

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthFailure(
          'Sign-in did not return a user session. Please try again.',
        );
      }
      return AppUser.fromSupabaseUser(user);
    } on sb.AuthException catch (error) {
      throw AuthFailure(_readableMessage(error.message));
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw const AuthFailure(
        'Unable to reach Supabase Auth. Check your connection and try again.',
      );
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    try {
      final launched = await _client.auth.signInWithOAuth(
        sb.OAuthProvider.google,
        redirectTo: AuthService.oauthRedirectUrl,
        authScreenLaunchMode: sb.LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const AuthFailure(
          'Could not open Google sign-in in your browser. Please try again.',
        );
      }
    } on sb.AuthException catch (error) {
      throw AuthFailure(_readableMessage(error.message));
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw const AuthFailure(
        'Unable to start Google sign-in. Check your connection and try again.',
      );
    }
  }

  @override
  Future<SignUpOutcome> signUp({
    required String displayName,
    required String email,
    required String password,
    String preferredLanguage = 'en',
  }) async {
    try {
      final cleanedName = displayName.trim();
      final cleanedEmail = email.trim();

      // Primary path: create an immediately confirmed user via the deployed
      // `signup-user` Supabase Edge Function so sign-ups never hit Supabase's
      // shared 2-emails/hour built-in SMTP rate limit across devices.
      bool createdViaFunction = false;
      try {
        final fnRes = await _client.functions.invoke(
          'signup-user',
          body: {
            'display_name': cleanedName,
            'email': cleanedEmail,
            'password': password,
            'preferred_language': preferredLanguage,
          },
        );
        if (fnRes.status >= 200 && fnRes.status < 300) {
          createdViaFunction = true;
        }
      } on sb.FunctionException catch (fnError) {
        final details = fnError.details;
        final serverMsg = details is Map ? details['error']?.toString() : null;
        if (fnError.status == 400 ||
            fnError.status == 409 ||
            fnError.status == 422) {
          throw AuthFailure(
            (serverMsg != null && serverMsg.isNotEmpty)
                ? serverMsg
                : 'Registration could not be completed. Please check your details.',
          );
        }
        // For unexpected 5xx/404, fall back to standard Supabase signUp below.
      }

      if (createdViaFunction) {
        final signInRes = await _client.auth.signInWithPassword(
          email: cleanedEmail,
          password: password,
        );
        final signedInUser = signInRes.user;
        if (signedInUser != null) {
          try {
            await _client.from('profiles').upsert({
              'id': signedInUser.id,
              'display_name': cleanedName,
              'preferred_language': preferredLanguage,
            });
          } catch (_) {}
          return SignUpOutcome(
            user: AppUser.fromSupabaseUser(signedInUser),
            requiresEmailConfirmation: false,
          );
        }
        return const SignUpOutcome(
          user: null,
          requiresEmailConfirmation: false,
        );
      }

      final response = await _client.auth.signUp(
        email: cleanedEmail,
        password: password,
        data: {
          'display_name': cleanedName,
          'preferred_language': preferredLanguage,
        },
      );
      final user = response.user;
      if (user == null) {
        throw const AuthFailure(
          'Registration could not be completed. Please try again.',
        );
      }
      if (response.session == null &&
          user.identities != null &&
          user.identities!.isEmpty) {
        throw const AuthFailure(
          'An account with this email already exists. Try signing in with your existing password.',
        );
      }
      final hasSession = response.session != null;
      if (hasSession) {
        try {
          await _client.from('profiles').upsert({
            'id': user.id,
            'display_name': cleanedName,
            'preferred_language': preferredLanguage,
          });
        } catch (_) {}
      }
      return SignUpOutcome(
        user: hasSession ? AppUser.fromSupabaseUser(user) : null,
        requiresEmailConfirmation: !hasSession,
      );
    } on sb.AuthException catch (error) {
      throw AuthFailure(_readableMessage(error.message));
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw const AuthFailure(
        'Unable to reach Supabase Auth. Check your connection and try again.',
      );
    }
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: AuthService.passwordResetRedirectUrl,
      );
    } on sb.AuthException catch (error) {
      throw AuthFailure(_readableMessage(error.message));
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw const AuthFailure(
        'Unable to send password reset email. Check your connection and try again.',
      );
    }
  }

  static final _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  @override
  Future<AppUser> verifyRecoveryAndResetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    try {
      final raw = token.trim();
      sb.User? verifiedUser;

      // Support all Supabase recovery formats:
      // 1) Full redirect URL with PKCE ?code=... (e.g. http://localhost:3000/?code=...)
      // 2) Full redirect URL with #access_token=... / ?token_hash=...
      // 3) Raw PKCE UUID code
      // 4) 6-digit / 8-digit email OTP token
      final parsedUri = Uri.tryParse(raw);
      if (parsedUri != null &&
          parsedUri.hasScheme &&
          parsedUri.queryParameters['code'] != null &&
          parsedUri.queryParameters['code']!.isNotEmpty) {
        final sessionRes = await _client.auth.exchangeCodeForSession(
          parsedUri.queryParameters['code']!,
        );
        verifiedUser = sessionRes.session.user;
      } else if (parsedUri != null &&
          parsedUri.hasScheme &&
          (raw.contains('access_token=') || raw.contains('token_hash='))) {
        final sessionRes = await _client.auth.getSessionFromUrl(parsedUri);
        verifiedUser = sessionRes.session.user;
      } else if (_uuidPattern.hasMatch(raw)) {
        final sessionRes = await _client.auth.exchangeCodeForSession(raw);
        verifiedUser = sessionRes.session.user;
      } else {
        final verifyRes = await _client.auth.verifyOTP(
          email: email.trim(),
          token: raw,
          type: sb.OtpType.recovery,
        );
        if (verifyRes.session == null && verifyRes.user == null) {
          throw const AuthFailure(
            'Invalid or expired recovery code. Please request a new reset email.',
          );
        }
        verifiedUser = verifyRes.user;
      }

      final updateRes = await _client.auth.updateUser(
        sb.UserAttributes(password: newPassword),
      );
      final user = updateRes.user ?? verifiedUser;
      if (user == null) {
        throw const AuthFailure(
          'Password could not be updated. Please try again.',
        );
      }
      return AppUser.fromSupabaseUser(user);
    } on sb.AuthException catch (error) {
      throw AuthFailure(_readableMessage(error.message));
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw const AuthFailure(
        'Could not reset password. Please check the recovery link or code and try again.',
      );
    }
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    try {
      await _client.auth.updateUser(
        sb.UserAttributes(password: newPassword),
      );
    } on sb.AuthException catch (error) {
      throw AuthFailure(_readableMessage(error.message));
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw const AuthFailure(
        'Could not update password. Please try again.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on sb.AuthException catch (error) {
      throw AuthFailure(_readableMessage(error.message));
    } catch (_) {
      throw const AuthFailure('Could not sign out cleanly. Please try again.');
    }
  }

  String _readableMessage(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Invalid email or password. Please check your credentials.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Please confirm your email address from your inbox before signing in.';
    }
    if (lower.contains('already registered') ||
        lower.contains('user already exists')) {
      return 'An account with this email already exists. Try signing in instead.';
    }
    if (lower.contains('email rate limit')) {
      return 'Too many email requests right now. Please wait a few minutes and try again.';
    }
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    return raw.isEmpty ? 'Authentication failed. Please try again.' : raw;
  }
}

class UnconfiguredAuthService implements AuthService {
  const UnconfiguredAuthService();

  static const _configMessage =
      'Supabase is not configured. Launch with '
      '--dart-define=SUPABASE_URL=... and --dart-define=SUPABASE_ANON_KEY=...';

  @override
  bool get isConfigured => false;

  @override
  AppUser? get currentUser => null;

  @override
  Stream<AppUser?> get authStateChanges => const Stream<AppUser?>.empty();

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    throw const AuthFailure(_configMessage);
  }

  @override
  Future<void> signInWithGoogle() async {
    throw const AuthFailure(_configMessage);
  }

  @override
  Future<SignUpOutcome> signUp({
    required String displayName,
    required String email,
    required String password,
    String preferredLanguage = 'en',
  }) async {
    throw const AuthFailure(_configMessage);
  }

  @override
  Stream<bool> get passwordRecoveryEvents => const Stream<bool>.empty();

  @override
  Future<void> sendPasswordReset({required String email}) async {
    throw const AuthFailure(_configMessage);
  }

  @override
  Future<AppUser> verifyRecoveryAndResetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    throw const AuthFailure(_configMessage);
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    throw const AuthFailure(_configMessage);
  }

  @override
  Future<void> signOut() async {}
}
