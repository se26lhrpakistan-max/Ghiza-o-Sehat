import '../services/meal_service.dart';

class DailyMealSummary {
  const DailyMealSummary({
    required this.date,
    required this.mealCount,
    required this.estimatedMealCount,
    required this.unavailableMealCount,
    required this.totalCalories,
    required this.totalGrams,
  });

  final DateTime date;
  final int mealCount;
  final int estimatedMealCount;
  final int unavailableMealCount;
  final double totalCalories;
  final double totalGrams;
}

class FoodFrequency {
  const FoodFrequency({
    required this.food,
    required this.count,
    required this.sharePercent,
    required this.totalGrams,
    this.totalCalories,
  });

  final String food;
  final int count;
  final double sharePercent;
  final double totalGrams;
  final double? totalCalories;
}

class WeeklySummary {
  const WeeklySummary({
    required this.windowStart,
    required this.windowEnd,
    required this.totalMeals,
    required this.estimatedMealsCount,
    required this.unavailableMealsCount,
    required this.totalCalories,
    required this.totalGrams,
    required this.activeDaysCount,
    required this.estimatedDaysCount,
    required this.averageDailyCaloriesActive,
    required this.averageDailyCaloriesWindow,
    this.minDailyCalories,
    this.maxDailyCalories,
    required this.varietyCount,
    required this.mostFrequentFoods,
    required this.dailyBreakdown,
  });

  final DateTime windowStart;
  final DateTime windowEnd;
  final int totalMeals;
  final int estimatedMealsCount;
  final int unavailableMealsCount;
  final double totalCalories;
  final double totalGrams;
  final int activeDaysCount;
  final int estimatedDaysCount;
  final double averageDailyCaloriesActive;
  final double averageDailyCaloriesWindow;
  final double? minDailyCalories;
  final double? maxDailyCalories;
  final int varietyCount;
  final List<FoodFrequency> mostFrequentFoods;
  final List<DailyMealSummary> dailyBreakdown;
}

class _DayAcc {
  int mealCount = 0;
  int estimatedMealCount = 0;
  int unavailableMealCount = 0;
  double totalCalories = 0;
  double totalGrams = 0;
}

class _FoodAcc {
  int count = 0;
  double totalGrams = 0;
  double totalCalories = 0;
  bool hasEstimatedCalories = false;
}

DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

double _roundTo(double value, int decimals) {
  final factor = switch (decimals) {
    1 => 10.0,
    2 => 100.0,
    _ => 10000.0,
  };
  return (value * factor).round() / factor;
}

WeeklySummary computeWeeklySummary(
  List<MealLog> logs, {
  DateTime? windowEnd,
  int days = 7,
}) {
  final resolvedEnd = _dateOnly(windowEnd ?? DateTime.now());
  final resolvedStart = _dateOnly(resolvedEnd.subtract(Duration(days: days - 1)));

  final orderedDays = <DateTime>[];
  final dayBuckets = <DateTime, _DayAcc>{};
  for (var offset = 0; offset < days; offset++) {
    final day = _dateOnly(resolvedStart.add(Duration(days: offset)));
    orderedDays.add(day);
    dayBuckets[day] = _DayAcc();
  }

  final foodBuckets = <String, _FoodAcc>{};
  var totalMeals = 0;
  var estimatedMealsCount = 0;
  var unavailableMealsCount = 0;
  var totalCalories = 0.0;
  var totalGrams = 0.0;

  for (final log in logs) {
    final localDay = _dateOnly(log.createdAt.toLocal());
    if (localDay.isBefore(resolvedStart) || localDay.isAfter(resolvedEnd)) {
      continue;
    }

    totalMeals++;
    totalGrams += log.portionGrams;

    final dayAcc = dayBuckets[localDay]!;
    dayAcc.mealCount++;
    dayAcc.totalGrams += log.portionGrams;

    final foodAcc = foodBuckets.putIfAbsent(log.confirmedFood, _FoodAcc.new);
    foodAcc.count++;
    foodAcc.totalGrams += log.portionGrams;

    if (log.hasCalories) {
      final kcal = log.calories!;
      estimatedMealsCount++;
      totalCalories += kcal;
      dayAcc.estimatedMealCount++;
      dayAcc.totalCalories += kcal;
      foodAcc.hasEstimatedCalories = true;
      foodAcc.totalCalories += kcal;
    } else {
      unavailableMealsCount++;
      dayAcc.unavailableMealCount++;
    }
  }

  final dailyBreakdown = orderedDays.map((day) {
    final acc = dayBuckets[day]!;
    return DailyMealSummary(
      date: day,
      mealCount: acc.mealCount,
      estimatedMealCount: acc.estimatedMealCount,
      unavailableMealCount: acc.unavailableMealCount,
      totalCalories: _roundTo(acc.totalCalories, 4),
      totalGrams: _roundTo(acc.totalGrams, 4),
    );
  }).toList();

  final activeDaysCount = dailyBreakdown.where((d) => d.mealCount > 0).length;
  final estimatedDays =
      dailyBreakdown.where((d) => d.estimatedMealCount > 0).toList();
  final estimatedDaysCount = estimatedDays.length;

  final avgActive = estimatedDaysCount > 0
      ? _roundTo(totalCalories / estimatedDaysCount, 2)
      : 0.0;
  final avgWindow = days > 0 ? _roundTo(totalCalories / days, 2) : 0.0;

  double? minDaily;
  double? maxDaily;
  if (estimatedDays.isNotEmpty) {
    minDaily = estimatedDays
        .map((d) => d.totalCalories)
        .reduce((a, b) => a < b ? a : b);
    maxDaily = estimatedDays
        .map((d) => d.totalCalories)
        .reduce((a, b) => a > b ? a : b);
  }

  final sortedEntries = foodBuckets.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.count.compareTo(a.value.count);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });

  final frequentFoods = sortedEntries.map((entry) {
    final acc = entry.value;
    return FoodFrequency(
      food: entry.key,
      count: acc.count,
      sharePercent:
          totalMeals > 0 ? _roundTo(acc.count * 100.0 / totalMeals, 1) : 0.0,
      totalGrams: _roundTo(acc.totalGrams, 4),
      totalCalories:
          acc.hasEstimatedCalories ? _roundTo(acc.totalCalories, 4) : null,
    );
  }).toList();

  return WeeklySummary(
    windowStart: resolvedStart,
    windowEnd: resolvedEnd,
    totalMeals: totalMeals,
    estimatedMealsCount: estimatedMealsCount,
    unavailableMealsCount: unavailableMealsCount,
    totalCalories: _roundTo(totalCalories, 4),
    totalGrams: _roundTo(totalGrams, 4),
    activeDaysCount: activeDaysCount,
    estimatedDaysCount: estimatedDaysCount,
    averageDailyCaloriesActive: avgActive,
    averageDailyCaloriesWindow: avgWindow,
    minDailyCalories: minDaily,
    maxDailyCalories: maxDaily,
    varietyCount: foodBuckets.length,
    mostFrequentFoods: frequentFoods,
    dailyBreakdown: dailyBreakdown,
  );
}

DailyMealSummary computeTodaySummary(List<MealLog> logs, {DateTime? today}) {
  final summary = computeWeeklySummary(
    logs,
    windowEnd: today ?? DateTime.now(),
    days: 1,
  );
  return summary.dailyBreakdown.first;
}
