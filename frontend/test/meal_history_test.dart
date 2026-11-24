import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ghiza_o_sehat/api_service.dart';
import 'package:ghiza_o_sehat/screens/meal_history_screen.dart';
import 'package:ghiza_o_sehat/services/meal_service.dart';

void main() {
  testWidgets('MealHistoryScreen shows empty state when no meals logged',
      (tester) async {
    final mealService = MockMealService(initialLogs: []);

    await tester.pumpWidget(
      MaterialApp(
        home: MealHistoryScreen(
          mealService: mealService,
          userId: 'test-user-123',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Meal History'), findsOneWidget);
    expect(find.textContaining('No meals logged yet'), findsOneWidget);
  });

  testWidgets('MealHistoryScreen displays logs and handles deletion',
      (tester) async {
    final log = MealLog(
      id: 'log-1',
      confirmedFood: 'chapati',
      portionGrams: 50.0,
      calories: 129.5,
      createdAt: DateTime(2026, 11, 17, 12, 0),
      predictedClass: 'chapati',
      predictionConfidence: 95.0,
    );
    final mealService = MockMealService(initialLogs: [log]);

    await tester.pumpWidget(
      MaterialApp(
        home: MealHistoryScreen(
          mealService: mealService,
          userId: 'test-user-123',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('chapati'), findsOneWidget);
    expect(find.text('129.5 kcal · 50 g'), findsOneWidget);

    // Tap delete button
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    expect(find.text('Delete Meal Log'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No meals logged yet'), findsOneWidget);
  });

  testWidgets(
      'MealHistoryScreen displays unavailable meals, filters, and supports editing via backend API',
      (tester) async {
    final now = DateTime(2026, 11, 21, 13, 0);
    final api = ApiService(
      client: MockClient((request) async {
        if (request.url.path == '/estimate-calories') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final grams = (body['portion_grams'] as num).toDouble();
          return http.Response(
            jsonEncode({
              'status': 'estimated',
              'confirmed_food': 'chapati',
              'portion_grams': grams,
              'kcal_per_100g': 259,
              'calories': 259.0 * grams / 100.0,
              'source_name': 'Food Composition Table for Pakistan (FAO)',
              'source_reference': 'row 19',
              'notes': ['Estimate note'],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      }),
    );
    addTearDown(api.close);

    final mealService = MockMealService(
      initialLogs: [
        MealLog(
          id: 'log-est',
          confirmedFood: 'chapati',
          portionGrams: 50,
          calories: 129.5,
          nutritionStatus: 'estimated',
          createdAt: now,
          predictedClass: 'chapati',
          predictionConfidence: 90,
        ),
        MealLog(
          id: 'log-unavail',
          confirmedFood: 'biryani',
          portionGrams: 200,
          calories: null,
          nutritionStatus: 'unavailable',
          createdAt: now.subtract(const Duration(hours: 2)),
          predictedClass: 'biryani',
          predictionConfidence: 82,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MealHistoryScreen(
          mealService: mealService,
          userId: 'user-1',
          api: api,
          availableClasses: const ['chapati', 'biryani'],
          referenceDate: now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('129.5 kcal · 50 g'), findsOneWidget);
    expect(find.text('Calories unavailable · 200 g'), findsOneWidget);

    // Filter to verified-calorie meals only.
    await tester.tap(find.text('With calories'));
    await tester.pumpAndSettle();
    expect(find.text('129.5 kcal · 50 g'), findsOneWidget);
    expect(find.text('Calories unavailable · 200 g'), findsNothing);

    // Edit chapati log weight from 50 g to 100 g -> 259.0 kcal.
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Edit Meal Log'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('editMealWeightField')),
      '100',
    );
    await tester.tap(find.byKey(const Key('saveEditedMealButton')));
    await tester.pumpAndSettle();

    expect(find.text('259.0 kcal · 100 g'), findsOneWidget);
  });
}
