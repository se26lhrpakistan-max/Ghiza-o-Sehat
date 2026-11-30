import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiza_o_sehat/api_service.dart';
import 'package:ghiza_o_sehat/screens/chat_screen.dart';
import 'package:ghiza_o_sehat/screens/home_screen.dart';
import 'package:ghiza_o_sehat/screens/scan_meal_screen.dart';
import 'package:ghiza_o_sehat/screens/weekly_summary_screen.dart';
import 'package:ghiza_o_sehat/services/auth_service.dart';
import 'package:ghiza_o_sehat/services/meal_service.dart';
import 'package:ghiza_o_sehat/services/weekly_summary_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  group('ApiService Gemini endpoints', () {
    test('explainMeal posts grounded payload and parses MealExplanation', () async {
      Map<String, dynamic>? capturedBody;
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/explain-meal');
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'food': 'chapati',
            'language': 'roman_ur',
            'grounded_on_database': true,
            'summary': '50 g chapati mein 129.5 kcal hain.',
            'healthier_alternatives': ['Daal aur kachumber salad ke sath khayein.'],
            'portion_tip': 'Aik chhoti chapati kafi hoti hai.',
            'disclaimer': 'General wellness guidance only.',
            'model': 'gemini-2.5-flash',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = ApiService(baseUrl: 'http://127.0.0.1:8000', client: client);
      final explanation = await api.explainMeal(
        food: 'chapati',
        portionGrams: 50,
        estimatedCalories: 129.5,
        kcalPer100g: 259,
        nutritionStatus: 'estimated',
        source: 'FAO Pakistan Food Composition Table (2001)',
        portionContext: '1 small homemade chapati',
        language: 'roman_ur',
      );

      expect(capturedBody?['food'], 'chapati');
      expect(capturedBody?['estimated_calories'], 129.5);
      expect(capturedBody?['language'], 'roman_ur');
      expect(explanation.groundedOnDatabase, isTrue);
      expect(explanation.healthierAlternatives, hasLength(1));
      expect(explanation.model, 'gemini-2.5-flash');
      api.close();
    });

    test('explainMeal surfaces backend 503 detail cleanly', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({'detail': 'GEMINI_API_KEY is missing on backend.'}),
          503,
        );
      });

      final api = ApiService(baseUrl: 'http://127.0.0.1:8000', client: client);
      expect(
        () => api.explainMeal(
          food: 'chapati',
          portionGrams: 50,
          nutritionStatus: 'estimated',
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'GEMINI_API_KEY is missing on backend.',
          ),
        ),
      );
      api.close();
    });

    test('weeklyExplanation serializes WeeklySummary with ISO dates', () async {
      Map<String, dynamic>? capturedBody;
      final client = MockClient((request) async {
        expect(request.url.path, '/weekly-explanation');
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'language': 'en',
            'headline': 'You logged 1 verified chapati meal this week.',
            'highlights': ['Total estimated intake: 129.5 kcal across 1 active day.'],
            'next_week_focus': 'Add a side of cucumber raita or mixed salad.',
            'disclaimer': 'Educational only.',
            'model': 'gemini-2.5-flash',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final summary = computeWeeklySummary(
        [
          MealLog(
            id: 'm1',
            confirmedFood: 'chapati',
            portionGrams: 50,
            calories: 129.5,
            nutritionStatus: 'estimated',
            createdAt: DateTime(2026, 11, 21, 13, 0),
            predictedClass: 'chapati',
            predictionConfidence: 0.95,
          ),
        ],
        windowEnd: DateTime(2026, 11, 21),
      );

      final api = ApiService(baseUrl: 'http://127.0.0.1:8000', client: client);
      final narrative = await api.weeklyExplanation(summary: summary, language: 'en');

      final payloadSummary = capturedBody?['weekly_summary'] as Map<String, dynamic>;
      expect(payloadSummary['window_end'], '2026-11-21');
      expect(payloadSummary['total_calories'], 129.5);
      expect(narrative.headline, contains('1 verified chapati meal'));
      api.close();
    });

    test('chat posts history and recent_meals to /chat', () async {
      Map<String, dynamic>? capturedBody;
      final client = MockClient((request) async {
        expect(request.url.path, '/chat');
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'language': 'en',
            'reply': 'Pair one chapati with grilled chicken and fresh salad.',
            'suggested_follow_ups': ['Healthy snacks with chai?'],
            'disclaimer': 'General wellness guidance only.',
            'model': 'gemini-2.5-flash',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = ApiService(baseUrl: 'http://127.0.0.1:8000', client: client);
      final reply = await api.chat(
        message: 'Dinner advice?',
        history: const [WellnessChatTurn(role: 'user', content: 'Hi')],
        recentMeals: const [
          RecentMealSummaryItem(
            food: 'chapati',
            portionGrams: 50,
            calories: 129.5,
            nutritionStatus: 'estimated',
          ),
        ],
        language: 'en',
      );

      expect((capturedBody?['history'] as List).length, 1);
      expect((capturedBody?['recent_meals'] as List).length, 1);
      expect(reply.suggestedFollowUps, ['Healthy snacks with chai?']);
      api.close();
    });
  });

  group('Step 24 Flutter UI integration', () {
    testWidgets('MealScreen renders AI meal explanation and keeps single TextField', (tester) async {
      String? requestedLanguage;
      final client = MockClient((request) async {
        if (request.url.path == '/classes') {
          return http.Response(
            jsonEncode({'classes': ['chapati', 'biryani'], 'count': 2}),
            200,
          );
        }
        if (request.url.path == '/predict') {
          return http.Response(
            jsonEncode({
              'prediction': 'chapati',
              'confidence': 95.0,
              'top3': [
                {'class': 'chapati', 'confidence': 95.0},
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/estimate-calories') {
          return http.Response(
            jsonEncode({
              'status': 'estimated',
              'confirmed_food': 'chapati',
              'portion_grams': 50.0,
              'kcal_per_100g': 259.0,
              'calories': 129.5,
              'source_name': 'FAO Pakistan Food Composition Table (2001)',
              'source_reference': 'Table 1',
              'notes': ['Calculated from cooked weight.'],
            }),
            200,
          );
        }
        if (request.url.path == '/explain-meal') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          requestedLanguage = body['language'] as String?;
          return http.Response(
            jsonEncode({
              'food': 'chapati',
              'language': 'roman_ur',
              'grounded_on_database': true,
              'summary': '50 g chapati mein 129.5 kcal hain.',
              'healthier_alternatives': [
                'Daal aur sabzi ke sath balance karein.',
              ],
              'portion_tip': 'Salad ke sath aik chhoti chapati kafi hai.',
              'disclaimer': 'Yeh sirf aam maloomat hai.',
              'model': 'gemini-2.5-flash',
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final api = ApiService(baseUrl: 'http://127.0.0.1:8000', client: client);
      await tester.pumpWidget(
        MaterialApp(
          home: MealScreen(
            api: api,
            pickPhoto: () async => XFile.fromData(
              Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]),
              name: 'chapati.jpg',
              mimeType: 'image/jpeg',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Select food photograph'));
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable).first;
      final confirmCheckbox = find.byType(CheckboxListTile);
      await tester.scrollUntilVisible(
        confirmCheckbox,
        250,
        scrollable: scrollable,
      );
      await tester.tap(confirmCheckbox);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byType(TextField),
        250,
        scrollable: scrollable,
      );
      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), '50');
      await tester.pump();

      final estimateBtn = find.text('Estimate calories');
      await tester.scrollUntilVisible(
        estimateBtn,
        250,
        scrollable: scrollable,
      );
      await tester.tap(estimateBtn);
      await tester.pumpAndSettle();

      final langChip = find.byKey(const Key('mealLangChip_roman_ur'));
      await tester.scrollUntilVisible(langChip, 250, scrollable: scrollable);
      await tester.tap(langChip);
      await tester.pump();

      final explainBtn = find.byKey(const Key('explainMealButton'));
      await tester.scrollUntilVisible(explainBtn, 250, scrollable: scrollable);
      await tester.tap(explainBtn);
      await tester.pumpAndSettle();

      expect(requestedLanguage, 'roman_ur');
      await tester.scrollUntilVisible(
        find.byKey(const Key('mealExplanationCard')),
        250,
        scrollable: scrollable,
      );
      expect(find.byKey(const Key('mealExplanationCard')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('mealExplanationCard')),
          matching: find.byType(TextField),
        ),
        findsNothing,
      );
      expect(find.text('50 g chapati mein 129.5 kcal hain.'), findsOneWidget);
      expect(
        find.text('• Daal aur sabzi ke sath balance karein.'),
        findsOneWidget,
      );
      api.close();
    });

    testWidgets('WeeklySummaryScreen narrates stats in selected language', (tester) async {
      final mealService = MockMealService();
      await mealService.saveMeal(
        userId: 'u1',
        confirmedFood: 'chapati',
        portionGrams: 50,
        calories: 129.5,
        nutritionStatus: 'estimated',
      );

      String? capturedLang;
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        capturedLang = body['language'] as String?;
        return http.Response(
          jsonEncode({
            'language': 'ur',
            'headline': 'اس ہفتے آپ نے 129.5 کیلوریز والا ایک کھانا محفوظ کیا۔',
            'highlights': ['چپاتی سب سے زیادہ کھائی گئی غذا تھی۔'],
            'next_week_focus': 'کھانے کے ساتھ سلاد اور دہی شامل کریں۔',
            'disclaimer': 'صرف عمومی صحت کی معلومات کے لیے۔',
            'model': 'gemini-2.5-flash',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = ApiService(baseUrl: 'http://127.0.0.1:8000', client: client);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeeklySummaryScreen(
              mealService: mealService,
              userId: 'u1',
              api: api,
              referenceDate: DateTime.now(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable).first;
      final langChip = find.byKey(const Key('weeklyLangChip_ur'));
      await tester.scrollUntilVisible(langChip, 300, scrollable: scrollable);
      await tester.tap(langChip);
      await tester.pump();

      final narrateBtn = find.byKey(const Key('narrateWeeklyButton'));
      await tester.scrollUntilVisible(narrateBtn, 300, scrollable: scrollable);
      await tester.tap(narrateBtn);
      await tester.pumpAndSettle();

      expect(capturedLang, 'ur');
      await tester.scrollUntilVisible(
        find.byKey(const Key('weeklyNarrativeCard')),
        200,
        scrollable: scrollable,
      );
      expect(find.byKey(const Key('weeklyNarrativeCard')), findsOneWidget);
      expect(
        find.text('اس ہفتے آپ نے 129.5 کیلوریز والا ایک کھانا محفوظ کیا۔'),
        findsOneWidget,
      );
      api.close();
    });

    testWidgets('ChatScreen sends question with recent meal context and renders follow-ups', (tester) async {
      final mealService = MockMealService();
      await mealService.saveMeal(
        userId: 'u1',
        confirmedFood: 'chapati',
        portionGrams: 100,
        calories: 259,
        nutritionStatus: 'estimated',
      );

      List<dynamic>? sentRecentMeals;
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        sentRecentMeals = body['recent_meals'] as List<dynamic>?;
        return http.Response(
          jsonEncode({
            'language': 'en',
            'reply': 'Pair your chapati with less oil salan and fresh salad.',
            'suggested_follow_ups': ['Best evening chai snacks?'],
            'disclaimer': 'Educational guidance only.',
            'model': 'gemini-2.5-flash',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = ApiService(baseUrl: 'http://127.0.0.1:8000', client: client);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatScreen(
              api: api,
              mealService: mealService,
              userId: 'u1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('chatRecentMealsToggle')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('chatInputField')),
        'How can I balance dinner?',
      );
      await tester.tap(find.byKey(const Key('chatSendButton')));
      await tester.pumpAndSettle();

      expect(sentRecentMeals, isNotEmpty);
      expect((sentRecentMeals!.first as Map<String, dynamic>)['food'], 'chapati');
      expect(find.text('How can I balance dinner?'), findsOneWidget);
      expect(
        find.text('Pair your chapati with less oil salan and fresh salad.'),
        findsOneWidget,
      );
      expect(find.text('Best evening chai snacks?'), findsOneWidget);
      api.close();
    });

    test('ApiService.chat auto-discovers fallback URL when default URL is unreachable', () async {
      final client = MockClient((request) async {
        if (request.url.toString().startsWith(ApiService.defaultUrl) ||
            request.url.host == '127.0.0.1') {
          throw http.ClientException('Connection refused');
        }
        if (request.url.toString() == 'http://192.168.1.7:8000/health') {
          return http.Response(
            jsonEncode({'status': 'healthy', 'classes_count': 17}),
            200,
          );
        }
        if (request.url.toString() == 'http://192.168.1.7:8000/chat') {
          return http.Response(
            jsonEncode({
              'language': 'en',
              'reply': 'Walaikum Assalam! How can I help with your meal?',
              'suggested_follow_ups': ['Healthy dinner tips?'],
              'disclaimer': 'Educational guidance only.',
              'model': 'gemini-3.5-flash-lite',
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final api = ApiService(client: client);
      final reply = await api.chat(message: 'aoa');

      expect(api.baseUrl, 'http://192.168.1.7:8000');
      expect(reply.reply, contains('Walaikum Assalam'));
      api.close();
    });

    testWidgets('HomeScreen shares its internal ApiService across Meal, Weekly, and Coach tabs', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            user: const AppUser(
              id: 'u1',
              email: 'amna@example.com',
              displayName: 'Amna Saleem',
              preferredLanguage: 'en',
            ),
            onSignOut: () async {},
            mealService: MockMealService(),
          ),
        ),
      );
      await tester.pump();

      final meal = tester.widget<MealScreen>(
        find.byType(MealScreen, skipOffstage: false),
      );
      final weekly = tester.widget<WeeklySummaryScreen>(
        find.byType(WeeklySummaryScreen, skipOffstage: false),
      );
      final chat = tester.widget<ChatScreen>(
        find.byType(ChatScreen, skipOffstage: false),
      );

      expect(meal.api, isNotNull);
      expect(identical(meal.api, weekly.api), isTrue);
      expect(identical(meal.api, chat.api), isTrue);
    });
  });
}
