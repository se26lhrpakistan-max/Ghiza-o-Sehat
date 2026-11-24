import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiza_o_sehat/api_service.dart';
import 'package:ghiza_o_sehat/screens/scan_meal_screen.dart';
import 'package:ghiza_o_sehat/services/auth_service.dart';
import 'package:ghiza_o_sehat/services/meal_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';

class _RecordingMealService extends MockMealService {
  Uint8List? lastSavedImageBytes;
  String? lastSavedImageMimeType;
  int saveCount = 0;

  @override
  Future<MealLog> saveMeal({
    required String userId,
    required String confirmedFood,
    required double portionGrams,
    double? calories,
    String nutritionStatus = 'estimated',
    double? kcalPer100g,
    String? sourceName,
    String? sourceReference,
    String? predictedClass,
    double? predictionConfidence,
    List<dynamic>? top3,
    Map<String, dynamic>? preparationContext,
    Uint8List? imageBytes,
    String? imageMimeType,
  }) {
    saveCount++;
    lastSavedImageBytes = imageBytes;
    lastSavedImageMimeType = imageMimeType;
    return super.saveMeal(
      userId: userId,
      confirmedFood: confirmedFood,
      portionGrams: portionGrams,
      calories: calories,
      nutritionStatus: nutritionStatus,
      kcalPer100g: kcalPer100g,
      sourceName: sourceName,
      sourceReference: sourceReference,
      predictedClass: predictedClass,
      predictionConfidence: predictionConfidence,
      top3: top3,
      preparationContext: preparationContext,
      imageBytes: imageBytes,
      imageMimeType: imageMimeType,
    );
  }
}

ApiService _buildMockApi() {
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
          'confidence': 93.5,
          'top3': [
            {'class': 'chapati', 'confidence': 93.5},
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
          'source_name': 'Food Composition Table for Pakistan (FAO)',
          'source_reference': 'Row 19, page 8',
          'notes': ['Plain wheat chapati only.'],
        }),
        200,
      );
    }
    return http.Response('Not found', 404);
  });
  return ApiService(baseUrl: 'http://127.0.0.1:8000', client: client);
}

Uint8List _fakeLargeJpegBytes() {
  return Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(140, 1)]);
}

void main() {
  testWidgets(
    'MealScreen shows certainty/assumption disclaimers and omits photo unless opted in',
    (tester) async {
      final api = _buildMockApi();
      final mealService = _RecordingMealService();

      await tester.pumpWidget(
        MaterialApp(
          home: MealScreen(
            api: api,
            mealService: mealService,
            user: const AppUser(
              id: 'user-1',
              email: 'amna@example.com',
              displayName: 'Amna',
              preferredLanguage: 'en',
            ),
            pickPhoto: () async => XFile.fromData(
              _fakeLargeJpegBytes(),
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
      await tester.scrollUntilVisible(
        find.byKey(const Key('confidenceNotCertaintyNote')),
        200,
        scrollable: scrollable,
      );
      expect(
        find.text('Visual model confidence is not nutritional certainty.'),
        findsOneWidget,
      );

      final confirmBox = find.byType(CheckboxListTile);
      await tester.scrollUntilVisible(confirmBox, 250, scrollable: scrollable);
      expect(confirmBox, findsOneWidget);
      await tester.tap(confirmBox);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byType(TextField),
        250,
        scrollable: scrollable,
      );
      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), '50');
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('Estimate calories'),
        250,
        scrollable: scrollable,
      );
      await tester.tap(find.text('Estimate calories'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('calorieEstimateDisclaimer')),
        250,
        scrollable: scrollable,
      );
      expect(
        find.byKey(const Key('calorieEstimateDisclaimer')),
        findsOneWidget,
      );

      final saveToggleFinder = find.byKey(const Key('savePhotoToggle'));
      await tester.scrollUntilVisible(saveToggleFinder, 250, scrollable: scrollable);
      final toggle = tester.widget<SwitchListTile>(saveToggleFinder);
      expect(toggle.value, isFalse);

      final saveBtn = find.byKey(const Key('saveMealButton'));
      await tester.scrollUntilVisible(saveBtn, 250, scrollable: scrollable);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(mealService.saveCount, 1);
      expect(mealService.lastSavedImageBytes, isNull);
      expect(mealService.lastSavedImageMimeType, isNull);

      api.close();
    },
  );

  testWidgets(
    'MealScreen includes photo bytes privately when savePhotoToggle is enabled',
    (tester) async {
      final api = _buildMockApi();
      final mealService = _RecordingMealService();

      await tester.pumpWidget(
        MaterialApp(
          home: MealScreen(
            api: api,
            mealService: mealService,
            user: const AppUser(
              id: 'user-1',
              email: 'amna@example.com',
              displayName: 'Amna',
              preferredLanguage: 'en',
            ),
            pickPhoto: () async => XFile.fromData(
              _fakeLargeJpegBytes(),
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
      final confirmBox = find.byType(CheckboxListTile);
      await tester.scrollUntilVisible(confirmBox, 250, scrollable: scrollable);
      await tester.tap(confirmBox);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byType(TextField),
        250,
        scrollable: scrollable,
      );
      await tester.enterText(find.byType(TextField), '50');
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('Estimate calories'),
        250,
        scrollable: scrollable,
      );
      await tester.tap(find.text('Estimate calories'));
      await tester.pumpAndSettle();

      final saveToggleFinder = find.byKey(const Key('savePhotoToggle'));
      await tester.scrollUntilVisible(saveToggleFinder, 250, scrollable: scrollable);
      await tester.tap(saveToggleFinder);
      await tester.pump();

      final saveBtn = find.byKey(const Key('saveMealButton'));
      await tester.scrollUntilVisible(saveBtn, 250, scrollable: scrollable);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(mealService.saveCount, 1);
      expect(mealService.lastSavedImageBytes, isNotNull);
      expect(mealService.lastSavedImageMimeType, 'image/jpeg');

      api.close();
    },
  );
}
