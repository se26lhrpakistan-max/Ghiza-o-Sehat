import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ghiza_o_sehat/api_service.dart';
import 'package:ghiza_o_sehat/main.dart';
import 'package:ghiza_o_sehat/services/auth_service.dart';
import 'package:ghiza_o_sehat/services/device_auth_throttle.dart';

class FakeAuthService implements AuthService {
  FakeAuthService({this.requireEmailConfirmation = false});

  final bool requireEmailConfirmation;
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _user;
  String? lastPreferredLanguage;
  String? lastResetEmailRequested;
  int googleSignInCalls = 0;
  String _validPassword = 'secret123';

  @override
  bool get isConfigured => true;

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> get authStateChanges => _controller.stream;

  @override
  Stream<bool> get passwordRecoveryEvents => const Stream<bool>.empty();

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    if (password != _validPassword) {
      throw const AuthFailure(
        'Invalid email or password. Please check your credentials.',
      );
    }
    _user = AppUser(
      id: 'user-1',
      email: email,
      displayName: 'Amna Saleem',
    );
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<void> signInWithGoogle() async {
    googleSignInCalls++;
    _user = const AppUser(
      id: 'google-user-1',
      email: 'amna.google@gmail.com',
      displayName: 'Amna Saleem',
    );
    _controller.add(_user);
  }

  @override
  Future<SignUpOutcome> signUp({
    required String displayName,
    required String email,
    required String password,
    String preferredLanguage = 'en',
  }) async {
    lastPreferredLanguage = preferredLanguage;
    if (email == 'taken@example.com') {
      throw const AuthFailure(
        'An account with this email already exists. Try signing in instead.',
      );
    }
    final created = AppUser(
      id: 'user-2',
      email: email,
      displayName: displayName,
      preferredLanguage: preferredLanguage,
    );
    if (requireEmailConfirmation) {
      return const SignUpOutcome(
        user: null,
        requiresEmailConfirmation: true,
      );
    }
    _user = created;
    _controller.add(_user);
    return SignUpOutcome(
      user: created,
      requiresEmailConfirmation: false,
    );
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    lastResetEmailRequested = email;
  }

  @override
  Future<AppUser> verifyRecoveryAndResetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    if (token != '654321') {
      throw const AuthFailure('Invalid or expired recovery code.');
    }
    _validPassword = newPassword;
    _user = AppUser(
      id: 'user-1',
      email: email,
      displayName: 'Amna Saleem',
    );
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    _validPassword = newPassword;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }

  void dispose() => _controller.close();
}

ApiService _mockApi() => ApiService(
  client: MockClient(
    (_) async => http.Response(
      jsonEncode({
        'classes': ['chapati', 'biryani'],
        'count': 2,
      }),
      200,
    ),
  ),
);

void main() {
  setUp(() {
    DeviceAuthThrottle.instance.reset();
  });

  tearDown(() {
    DeviceAuthThrottle.instance.reset();
  });

  testWidgets('login validation, error state, sign-in and sign-out flow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = FakeAuthService();
    final api = _mockApi();
    addTearDown(() {
      auth.dispose();
      api.close();
    });

    await tester.pumpWidget(MainApp(auth: auth, api: api));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);

    // Trigger empty validation
    await tester.tap(find.byKey(const Key('loginSubmitButton')));
    await tester.pumpAndSettle();
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);

    // Invalid email validation
    await tester.enterText(
      find.byKey(const Key('loginEmailField')),
      'not-an-email',
    );
    await tester.enterText(
      find.byKey(const Key('loginPasswordField')),
      'wrongpass',
    );
    await tester.tap(find.byKey(const Key('loginSubmitButton')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    // Wrong credentials -> authError banner
    await tester.enterText(
      find.byKey(const Key('loginEmailField')),
      'ayesha@example.com',
    );
    await tester.tap(find.byKey(const Key('loginSubmitButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('authError')), findsOneWidget);
    expect(find.textContaining('Invalid email or password'), findsOneWidget);

    // Valid credentials -> lands on MealScreen with user name and sign-out button
    await tester.enterText(
      find.byKey(const Key('loginPasswordField')),
      'secret123',
    );
    await tester.tap(find.byKey(const Key('loginSubmitButton')));
    await tester.pumpAndSettle();

    expect(find.text('Understand your meal'), findsOneWidget);
    expect(find.text('Amna Saleem'), findsOneWidget);

    // Sign out -> returns to LoginScreen
    await tester.tap(find.byKey(const Key('signOutButton')));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('register validation, language selection and account creation', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = FakeAuthService();
    final api = _mockApi();
    addTearDown(() {
      auth.dispose();
      api.close();
    });

    await tester.pumpWidget(MainApp(auth: auth, api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('goToRegisterButton')));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);

    // Validation checks: short password and mismatched confirmation
    await tester.enterText(
      find.byKey(const Key('registerNameField')),
      'Faiz Ahmed',
    );
    await tester.enterText(
      find.byKey(const Key('registerEmailField')),
      'faiz@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('registerPasswordField')),
      'short',
    );
    await tester.enterText(
      find.byKey(const Key('registerConfirmPasswordField')),
      'different',
    );
    await tester.tap(find.byKey(const Key('registerSubmitButton')));
    await tester.pumpAndSettle();

    expect(
      find.text('Password must be at least 8 characters.'),
      findsOneWidget,
    );
    expect(find.text('Passwords do not match.'), findsOneWidget);

    // Select Roman Urdu as preferred language
    await tester.tap(find.byKey(const Key('registerLanguageDropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Roman Urdu').last);
    await tester.pumpAndSettle();

    // Fix passwords and submit
    await tester.enterText(
      find.byKey(const Key('registerPasswordField')),
      'password123',
    );
    await tester.enterText(
      find.byKey(const Key('registerConfirmPasswordField')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('registerSubmitButton')));
    await tester.pumpAndSettle();

    expect(auth.lastPreferredLanguage, 'roman_ur');
    expect(find.text('Understand your meal'), findsOneWidget);
    expect(find.text('Faiz Ahmed'), findsOneWidget);
  });

  testWidgets('register with email confirmation returns to login with banner', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = FakeAuthService(requireEmailConfirmation: true);
    final api = _mockApi();
    addTearDown(() {
      auth.dispose();
      api.close();
    });

    await tester.pumpWidget(MainApp(auth: auth, api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('goToRegisterButton')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('registerNameField')),
      'Zainab Ali',
    );
    await tester.enterText(
      find.byKey(const Key('registerEmailField')),
      'zainab@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('registerPasswordField')),
      'password123',
    );
    await tester.enterText(
      find.byKey(const Key('registerConfirmPasswordField')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('registerSubmitButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('authInfoBanner')), findsOneWidget);
    expect(
      find.textContaining('Check your email to confirm your address'),
      findsOneWidget,
    );
  });

  testWidgets('forgot password sends reset email and updates password with OTP', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = FakeAuthService();
    final api = _mockApi();
    addTearDown(() {
      auth.dispose();
      api.close();
    });

    await tester.pumpWidget(MainApp(auth: auth, api: api));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('loginEmailField')),
      'ayesha@example.com',
    );
    await tester.tap(find.byKey(const Key('forgotPasswordButton')));
    await tester.pumpAndSettle();

    expect(find.text('Reset password'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sendResetEmailButton')));
    await tester.pumpAndSettle();

    expect(auth.lastResetEmailRequested, 'ayesha@example.com');
    expect(find.byKey(const Key('resetInfoBanner')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('resetOtpField')),
      '654321',
    );
    await tester.enterText(
      find.byKey(const Key('resetNewPasswordField')),
      'newpass123',
    );
    await tester.enterText(
      find.byKey(const Key('resetConfirmPasswordField')),
      'newpass123',
    );
    await tester.tap(find.byKey(const Key('confirmResetPasswordButton')));
    await tester.pumpAndSettle();

    // User is signed in automatically after password reset.
    expect(find.text('Amna Saleem'), findsOneWidget);
  });

  test('DeviceAuthThrottle locks only the local device for 10 minutes after 5 failures', () {
    final deviceA = DeviceAuthThrottle(persistToDisk: false);
    final deviceB = DeviceAuthThrottle(persistToDisk: false);
    final t0 = DateTime(2026, 12, 1, 14, 0, 0);

    // 4 failures on device A: still allowed.
    for (var i = 0; i < 4; i++) {
      expect(deviceA.recordFailure(now: t0), isNull);
    }
    expect(deviceA.remainingLockout(now: t0), isNull);

    // 5th failure locks device A for 10 minutes; device B is completely unaffected.
    final locked = deviceA.recordFailure(now: t0);
    expect(locked, const Duration(minutes: 10));
    expect(deviceA.remainingLockout(now: t0.add(const Duration(minutes: 5))),
        const Duration(minutes: 5));
    expect(deviceB.remainingLockout(now: t0), isNull);

    // After 10 minutes, device A unlocks automatically.
    expect(deviceA.remainingLockout(now: t0.add(const Duration(minutes: 10))),
        isNull);
  });

  testWidgets('Continue with Google signs in from Login and Register screens', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = FakeAuthService();
    final api = _mockApi();
    addTearDown(() {
      auth.dispose();
      api.close();
    });

    await tester.pumpWidget(MainApp(auth: auth, api: api));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('continueWithGoogleLoginButton')), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);

    await tester.tap(find.byKey(const Key('continueWithGoogleLoginButton')));
    await tester.pumpAndSettle();

    expect(auth.googleSignInCalls, 1);
    expect(find.text('Amna Saleem'), findsOneWidget);

    // Sign out and verify Register screen also exposes Continue with Google.
    await tester.tap(find.byKey(const Key('signOutButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('goToRegisterButton')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('continueWithGoogleRegisterButton')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('continueWithGoogleRegisterButton')));
    await tester.pumpAndSettle();

    expect(auth.googleSignInCalls, 2);
    expect(find.text('Amna Saleem'), findsOneWidget);
  });
}
