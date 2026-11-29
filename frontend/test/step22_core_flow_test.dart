import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ghiza_o_sehat/api_service.dart';
import 'package:ghiza_o_sehat/screens/home_screen.dart';
import 'package:ghiza_o_sehat/screens/scan_meal_screen.dart';
import 'package:ghiza_o_sehat/services/auth_service.dart';
import 'package:ghiza_o_sehat/services/meal_service.dart';
import 'package:ghiza_o_sehat/widgets/curry_disambiguation_card.dart';
import 'package:ghiza_o_sehat/widgets/food_search_dialog.dart';
import 'package:ghiza_o_sehat/widgets/portion_helper.dart';

void main() {
  testWidgets('PortionGuideWidget renders chapati and naan chips accurately',
      (tester) async {
    double? selectedGrams;
    String? selectedContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PortionGuideWidget(
            food: 'chapati',
            onSelectGrams: (grams) => selectedGrams = grams,
            onSelectContext: (ctx) => selectedContext = ctx,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Small (~40g)'), findsOneWidget);
    expect(find.text('Medium (~50g)'), findsOneWidget);
    expect(find.text('Large (~60g)'), findsOneWidget);
    expect(find.text('2 Chapatis (~100g)'), findsOneWidget);

    await tester.tap(find.text('Medium (~50g)'));
    await tester.pumpAndSettle();

    expect(selectedGrams, 50.0);
    expect(selectedContext, 'Medium (~50g)');

    // Verify naan renders naan options, never chapati options.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PortionGuideWidget(
            food: 'naan',
            onSelectGrams: (grams) => selectedGrams = grams,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Medium Naan (~120g)'), findsOneWidget);
    expect(find.text('2 Chapatis (~100g)'), findsNothing);
  });

  testWidgets('CurryDisambiguationCard offers Butter Chicken and Tikka Masala',
      (tester) async {
    String? selectedDish;
    var searchTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CurryDisambiguationCard(
            onSelectDish: (dish) => selectedDish = dish,
            onSearchOther: () => searchTapped = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Specific Dish Confirmation'), findsOneWidget);
    expect(find.text('Butter Chicken'), findsOneWidget);
    expect(find.text('Chicken Tikka Masala'), findsOneWidget);

    await tester.tap(find.text('Butter Chicken'));
    await tester.pumpAndSettle();
    expect(selectedDish, 'butter_chicken');

    await tester.tap(find.text('Other / Search'));
    await tester.pumpAndSettle();
    expect(searchTapped, isTrue);
  });

  testWidgets('FoodSearchDialog filters food classes and aliases in real time',
      (tester) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await FoodSearchDialog.show(
                context,
                classes: ['chapati', 'biryani', 'dal_makhani'],
              );
            },
            child: const Text('Open Search'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Search'));
    await tester.pumpAndSettle();

    expect(find.text('Search & Select Food'), findsOneWidget);
    expect(find.text('Chapati'), findsOneWidget);
    expect(find.text('Biryani'), findsOneWidget);
    expect(find.text('Dal Makhani'), findsOneWidget);

    // Alias search: typing "roti" matches Chapati.
    await tester.enterText(find.byType(TextField), 'roti');
    await tester.pumpAndSettle();
    expect(find.text('Chapati'), findsOneWidget);
    expect(find.text('Biryani'), findsNothing);

    // Filter by 'dal'
    await tester.enterText(find.byType(TextField), 'dal');
    await tester.pumpAndSettle();

    expect(find.text('Chapati'), findsNothing);
    expect(find.text('Biryani'), findsNothing);
    expect(find.text('Dal Makhani'), findsOneWidget);

    // Tap Dal Makhani
    await tester.tap(find.text('Dal Makhani'));
    await tester.pumpAndSettle();

    expect(result, 'dal_makhani');
  });

  testWidgets(
      'creamy_chicken_curry requires specific dish disambiguation before confirmation and saves unavailable meal',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final estimateBodies = <Map<String, dynamic>>[];
    final api = ApiService(
      client: MockClient((request) async {
        switch (request.url.path) {
          case '/classes':
            return http.Response(
              jsonEncode({
                'classes': ['chapati', 'creamy_chicken_curry', 'biryani'],
                'count': 3,
              }),
              200,
            );
          case '/predict':
            return http.Response(
              jsonEncode({
                'prediction': 'creamy_chicken_curry',
                'confidence': 72.5,
                'needs_confirmation': true,
                'model_version': 'v1',
                'top3': [
                  {'class': 'creamy_chicken_curry', 'confidence': 72.5},
                  {'class': 'biryani', 'confidence': 15.0},
                  {'class': 'chapati', 'confidence': 12.5},
                ],
              }),
              200,
            );
          case '/estimate-calories':
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            estimateBodies.add(body);
            return http.Response(
              jsonEncode({
                'status': 'unavailable',
                'confirmed_food': body['confirmed_food'],
                'reason': 'No supported nutrition data for Butter Chicken.',
              }),
              200,
            );
          default:
            return http.Response('Not found', 404);
        }
      }),
    );
    addTearDown(api.close);

    final mealService = MockMealService();
    const user = AppUser(
      id: 'user-curry-test',
      email: 'amna@example.com',
      displayName: 'Amna Saleem',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MealScreen(
          api: api,
          user: user,
          mealService: mealService,
          pickPhoto: () async => XFile.fromData(
            Uint8List.fromList([255, 216, 255, 0]),
            name: 'curry.jpg',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('selectPhoto')));
    await tester.pumpAndSettle();

    // Disambiguation card appears and blocks confirmation while raw creamy_chicken_curry is selected.
    expect(find.text('Specific Dish Confirmation'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('confirmYesButton')))
          .onPressed,
      isNull,
    );
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).onChanged,
      isNull,
    );

    // Choose specific dish "Butter Chicken".
    await tester.tap(find.text('Butter Chicken'));
    await tester.pumpAndSettle();

    // Confirmation button is now enabled.
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('confirmYesButton')))
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.byKey(const Key('confirmYesButton')));
    await tester.pumpAndSettle();

    // Tap bowl portion chip -> fills 150 g.
    await tester.tap(find.text('Small Bowl (~150g)'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Estimate calories'));
    await tester.pumpAndSettle();

    expect(estimateBodies.single['confirmed_food'], 'butter_chicken');
    expect(estimateBodies.single['portion_grams'], 150);
    expect(find.text('Nutrition data unavailable'), findsOneWidget);

    // Save unavailable meal without inventing calories.
    await tester.tap(find.byKey(const Key('saveMealButton')));
    await tester.pumpAndSettle();

    expect(mealService.currentLogs.length, 1);
    final saved = mealService.currentLogs.single;
    expect(saved.confirmedFood, 'butter_chicken');
    expect(saved.portionGrams, 150.0);
    expect(saved.nutritionStatus, 'unavailable');
    expect(saved.calories, isNull);
    expect(saved.portionContextLabel, 'Small Bowl (~150g)');
  });

  testWidgets('HomeScreen renders overview, recent meals, and switches tabs',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final api = ApiService(
      client: MockClient((request) async {
        if (request.url.path == '/health') {
          return http.Response(
            jsonEncode({
              'status': 'healthy',
              'model_ready': true,
              'model_version': 'v1',
              'classes_count': 17,
              'device': 'cpu',
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'classes': ['chapati', 'biryani'], 'count': 2}),
          200,
        );
      }),
    );
    addTearDown(api.close);

    final mealService = MockMealService(
      initialLogs: [
        MealLog(
          id: 'today-1',
          confirmedFood: 'chapati',
          portionGrams: 50,
          calories: 129.5,
          nutritionStatus: 'estimated',
          createdAt: DateTime.now(),
          predictedClass: 'chapati',
          predictionConfidence: 92,
        ),
      ],
    );

    const user = AppUser(
      id: 'user-home',
      email: 'amna@example.com',
      displayName: 'Amna Saleem',
      preferredLanguage: 'roman_ur',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          user: user,
          api: api,
          mealService: mealService,
          onSignOut: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Understand your meal'), findsOneWidget);
    // Backend status & class count banner must NOT appear on the Home screen.
    expect(find.textContaining('Backend connected'), findsNothing);
    expect(find.textContaining('classes ready'), findsNothing);
    expect(find.text("Today's Summary"), findsOneWidget);
    expect(find.text('Recent Meals'), findsOneWidget);
    expect(find.text('129.5 kcal · 50 g'), findsOneWidget);

    // Opening the menu drawer displays the user's preferred language cleanly.
    await tester.tap(find.byKey(const Key('homeMenuButton')));
    await tester.pumpAndSettle();
    expect(find.text('Roman Urdu'), findsAtLeastNWidgets(1));
    await tester.tapAt(const Offset(760, 400));
    await tester.pumpAndSettle();

    // Switch to Scan tab.
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    expect(find.text('Scan & confirm meal'), findsOneWidget);

    // Switch to History tab.
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('All (1)'), findsOneWidget);

    // Switch to Weekly tab.
    await tester.tap(find.text('Weekly'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Verified Calories'), findsOneWidget);
    expect(find.text('Most Frequent Foods'), findsOneWidget);
  });
}
