import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiza_o_sehat/screens/weekly_summary_screen.dart';
import 'package:ghiza_o_sehat/services/meal_service.dart';
import 'package:ghiza_o_sehat/services/weekly_summary_service.dart';

MealLog _meal({
  required String id,
  required String food,
  required double grams,
  double? calories,
  String status = 'estimated',
  required DateTime createdAt,
}) {
  return MealLog(
    id: id,
    confirmedFood: food,
    portionGrams: grams,
    calories: calories,
    nutritionStatus: status,
    createdAt: createdAt,
    predictedClass: food,
    predictionConfidence: 88,
  );
}

void main() {
  test('computeWeeklySummary handles empty logs cleanly', () {
    final summary = computeWeeklySummary(
      const [],
      windowEnd: DateTime(2026, 11, 21),
    );

    expect(summary.windowStart, DateTime(2026, 11, 15));
    expect(summary.windowEnd, DateTime(2026, 11, 21));
    expect(summary.totalMeals, 0);
    expect(summary.totalCalories, 0);
    expect(summary.minDailyCalories, isNull);
    expect(summary.maxDailyCalories, isNull);
    expect(summary.varietyCount, 0);
    expect(summary.dailyBreakdown.length, 7);
  });

  test(
      'computeWeeklySummary computes deterministic mixed totals, min/max, variety, and tie-breaking',
      () {
    final logs = [
      // Out of 7-day window (Nov 14 when window is Nov 15..21)
      _meal(
        id: 'old',
        food: 'chapati',
        grams: 100,
        calories: 259.0,
        createdAt: DateTime(2026, 11, 14, 12, 0),
      ),
      // Nov 19: 129.5 kcal
      _meal(
        id: 'm1',
        food: 'chapati',
        grams: 50,
        calories: 129.5,
        createdAt: DateTime(2026, 11, 19, 13, 0),
      ),
      // Nov 20: 259.0 kcal
      _meal(
        id: 'm2',
        food: 'chapati',
        grams: 100,
        calories: 259.0,
        createdAt: DateTime(2026, 11, 20, 20, 0),
      ),
      // Nov 21: unavailable foods only
      _meal(
        id: 'm3',
        food: 'biryani',
        grams: 250,
        calories: null,
        status: 'unavailable',
        createdAt: DateTime(2026, 11, 21, 13, 0),
      ),
      _meal(
        id: 'm4',
        food: 'dal_tadka',
        grams: 180,
        calories: null,
        status: 'unavailable',
        createdAt: DateTime(2026, 11, 21, 20, 0),
      ),
    ];

    final summary = computeWeeklySummary(
      logs,
      windowEnd: DateTime(2026, 11, 21),
    );

    expect(summary.totalMeals, 4);
    expect(summary.estimatedMealsCount, 2);
    expect(summary.unavailableMealsCount, 2);
    expect(summary.totalCalories, closeTo(388.5, 0.001));
    expect(summary.totalGrams, closeTo(580.0, 0.001));
    expect(summary.activeDaysCount, 3);
    expect(summary.estimatedDaysCount, 2);
    expect(summary.minDailyCalories, closeTo(129.5, 0.001));
    expect(summary.maxDailyCalories, closeTo(259.0, 0.001));
    expect(summary.averageDailyCaloriesActive, closeTo(194.25, 0.01));
    expect(summary.varietyCount, 3);

    expect(summary.mostFrequentFoods.first.food, 'chapati');
    expect(summary.mostFrequentFoods.first.count, 2);
    expect(summary.mostFrequentFoods[1].food, 'biryani');
    expect(summary.mostFrequentFoods[1].totalCalories, isNull);
    expect(summary.mostFrequentFoods[2].food, 'dal_tadka');
  });

  testWidgets('WeeklySummaryScreen displays KPI cards, chart, and week switching',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final mealService = MockMealService(
      initialLogs: [
        _meal(
          id: 'cur-1',
          food: 'chapati',
          grams: 50,
          calories: 129.5,
          createdAt: DateTime(2026, 11, 21, 12, 0),
        ),
        _meal(
          id: 'cur-2',
          food: 'biryani',
          grams: 250,
          calories: null,
          status: 'unavailable',
          createdAt: DateTime(2026, 11, 21, 19, 0),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: WeeklySummaryScreen(
          mealService: mealService,
          userId: 'user-1',
          showAppBar: true,
          referenceDate: DateTime(2026, 11, 21),
          onScanMealTap: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Weekly Analytics'), findsOneWidget);
    expect(find.text('Logged Meals'), findsOneWidget);
    expect(find.text('Weekly Calories'), findsOneWidget);
    expect(find.text('Daily Average'), findsOneWidget);
    expect(find.text('Food Variety'), findsOneWidget);
    expect(find.text('129.5 kcal'), findsAtLeastNWidgets(1));
    expect(find.text('2 dishes'), findsOneWidget);
    expect(find.text('Daily Verified Calories'), findsOneWidget);
    expect(find.text('Most Frequent Foods'), findsOneWidget);

    // Move to previous week -> empty state shown.
    await tester.tap(find.byKey(const Key('prevWeekButton')));
    await tester.pumpAndSettle();
    expect(find.text('No meals logged in this 7-day window.'), findsOneWidget);
    expect(find.text('Scan a Meal'), findsOneWidget);

    // Return to current week.
    await tester.tap(find.byKey(const Key('nextWeekButton')));
    await tester.pumpAndSettle();
    expect(find.text('Most Frequent Foods'), findsOneWidget);
  });
}
