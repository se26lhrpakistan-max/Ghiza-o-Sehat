import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiza_o_sehat/api_service.dart';
import 'package:ghiza_o_sehat/l10n/app_language.dart';
import 'package:ghiza_o_sehat/main.dart';
import 'package:ghiza_o_sehat/services/auth_service.dart';
import 'package:ghiza_o_sehat/services/meal_service.dart';
import 'package:ghiza_o_sehat/utils/food_labels.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _StubAuthService implements AuthService {
  _StubAuthService({this.user});

  final AppUser? user;
  final _controller = StreamController<AppUser?>.broadcast();

  @override
  bool get isConfigured => true;

  @override
  AppUser? get currentUser => user;

  @override
  Stream<AppUser?> get authStateChanges => _controller.stream;

  @override
  Stream<bool> get passwordRecoveryEvents => const Stream<bool>.empty();

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<AppUser> verifyRecoveryAndResetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async =>
      user ??
      AppUser(
        id: 'user-1',
        email: email,
        displayName: 'Ayesha',
        preferredLanguage: 'en',
      );

  @override
  Future<void> updatePassword({required String newPassword}) async {}

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    return user ??
        AppUser(
          id: 'user-1',
          email: email,
          displayName: 'Ayesha',
          preferredLanguage: 'en',
        );
  }

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<SignUpOutcome> signUp({
    required String displayName,
    required String email,
    required String password,
    String preferredLanguage = 'en',
  }) async {
    return SignUpOutcome(
      user: AppUser(
        id: 'user-1',
        email: email,
        displayName: displayName,
        preferredLanguage: preferredLanguage,
      ),
      requiresEmailConfirmation: false,
    );
  }

  @override
  Future<void> signOut() async {}
}

ApiService _stubApi() {
  final client = MockClient((request) async {
    if (request.url.path == '/health') {
      return http.Response(
        jsonEncode({
          'status': 'healthy',
          'model_ready': true,
          'model_version': 'v2',
          'classes_count': 36,
          'device': 'cpu',
        }),
        200,
      );
    }
    if (request.url.path == '/classes') {
      return http.Response(
        jsonEncode({
          'classes': ['chapati', 'biryani', 'nihari', 'karahi'],
          'count': 4,
        }),
        200,
      );
    }
    return http.Response('{}', 200);
  });
  return ApiService(baseUrl: 'http://test.local', client: client);
}

void main() {
  testWidgets(
    'LoginScreen switches between English (LTR), Urdu (RTL), and Roman Urdu (LTR)',
    (tester) async {
      final auth = _StubAuthService();
      await tester.pumpWidget(MainApp(auth: auth, api: _stubApi()));
      await tester.pumpAndSettle();

      // Default: English LTR
      expect(find.text('Welcome back'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('Welcome back'))),
        TextDirection.ltr,
      );

      // Switch to Urdu -> RTL
      await tester.tap(find.byKey(const Key('authLangChip_ur')));
      await tester.pumpAndSettle();
      expect(find.text('خوش آمدید'), findsOneWidget);
      expect(find.text('سائن ان کریں'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('خوش آمدید'))),
        TextDirection.rtl,
      );

      // Switch to Roman Urdu -> LTR
      await tester.tap(find.byKey(const Key('authLangChip_roman_ur')));
      await tester.pumpAndSettle();
      expect(find.text('Khush aamdeed'), findsOneWidget);
      expect(find.text('Sign in karein'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('Khush aamdeed'))),
        TextDirection.ltr,
      );
    },
  );

  testWidgets(
    'Signed-in user with Urdu preferredLanguage renders RTL HomeScreen and switches languages via AppBar menu',
    (tester) async {
      final urduUser = const AppUser(
        id: 'u-ur',
        email: 'ayesha@example.com',
        displayName: 'Ayesha',
        preferredLanguage: 'ur',
      );
      await tester.pumpWidget(
        MainApp(
          auth: _StubAuthService(user: urduUser),
          api: _stubApi(),
          mealService: MockMealService(),
        ),
      );
      await tester.pumpAndSettle();

      // Starts in Urdu + RTL
      expect(find.text('غذا و صحت'), findsOneWidget);
      expect(find.text('کھانا اسکین کریں'), findsOneWidget);
      expect(find.text('ہوم'), findsOneWidget);
      expect(find.text('اسکین'), findsOneWidget);
      expect(find.text('ریکارڈ'), findsOneWidget);
      expect(find.text('ہفتہ وار'), findsOneWidget);
      expect(find.text('کوچ'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('کھانا اسکین کریں'))),
        TextDirection.rtl,
      );

      // Switch to Roman Urdu via AppBar language menu
      await tester.tap(find.byKey(const Key('appLanguageMenuButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('appLanguageOption_roman_ur')));
      await tester.pumpAndSettle();

      expect(find.text('Khana scan karein'), findsOneWidget);
      expect(find.text('Haftawar'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('Khana scan karein'))),
        TextDirection.ltr,
      );

      // Switch to English via AppBar language menu
      await tester.tap(find.byKey(const Key('appLanguageMenuButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('appLanguageOption_en')));
      await tester.pumpAndSettle();

      expect(find.text('Scan a meal'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('Scan a meal'))),
        TextDirection.ltr,
      );
    },
  );

  test('All 36 Model V2 dishes have Urdu labels and verified nutrition flags', () {
    const v2Classes = [
      'aloo_gobi', 'aloo_gosht', 'bhindi', 'biryani', 'chai_tea',
      'chana_chaat', 'chana_masala', 'chapati', 'chapli_kebab',
      'chicken_roast', 'chicken_tikka', 'dal_tadka', 'fish',
      'gajar_ka_halwa', 'gulab_jamun', 'haleem', 'halwa_puri',
      'jalebi', 'kadhi_pakora', 'karahi', 'keema', 'kofta', 'korma',
      'kunna', 'malai_boti', 'mixed_sabzi', 'naan', 'nihari', 'pakode',
      'paratha', 'paye', 'ras_malai', 'saag', 'samosa', 'seekh_kebab',
      'sheermal',
    ];
    for (final dish in v2Classes) {
      expect(foodUrduName(dish), isNotEmpty, reason: 'Missing Urdu name for $dish');
      expect(hasVerifiedNutrition(dish), isTrue, reason: 'Expected verified nutrition for $dish');
      expect(
        localizedFoodName(dish, AppLanguage.ur),
        foodUrduName(dish),
      );
    }
  });
}
