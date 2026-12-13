import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ghiza_o_sehat/api_service.dart';
import 'package:ghiza_o_sehat/main.dart';

void main() {
  testWidgets('confirmation, weight, correction and unsupported meal flow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final requests = <Map<String, dynamic>>[];
    var uploads = 0;
    final api = ApiService(
      client: MockClient((request) async {
        switch (request.url.path) {
          case '/classes':
            return http.Response(
              jsonEncode({
                'classes': ['chapati', 'biryani', 'creamy_chicken_curry'],
                'count': 3,
              }),
              200,
            );
          case '/predict':
            uploads++;
            expect(
              request.headers['content-type'],
              contains('multipart/form-data'),
            );
            final multipart = latin1.decode(request.bodyBytes);
            expect(multipart, contains('name="file"'));
            expect(multipart, contains('image/jpeg'));
            return http.Response(
              jsonEncode({
                'prediction': 'chapati',
                'confidence': 80,
                'needs_confirmation': true,
                'model_version': 'v1',
                'top3': [
                  {'class': 'chapati', 'confidence': 80},
                  {'class': 'biryani', 'confidence': 15},
                  {'class': 'creamy_chicken_curry', 'confidence': 5},
                ],
              }),
              200,
            );
          case '/estimate-calories':
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            requests.add(body);
            expect(body['food_confirmed'], isTrue);
            expect(body['portion_grams'], 50);
            if (body['confirmed_food'] != 'chapati') {
              return http.Response(
                jsonEncode({
                  'status': 'unavailable',
                  'confirmed_food': body['confirmed_food'],
                  'reason': 'No supported nutrition data for this food.',
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({
                'status': 'estimated',
                'confirmed_food': 'chapati',
                'portion_grams': 50,
                'kcal_per_100g': 259,
                'calories': 129.5,
                'source_name': 'Pakistan food table',
                'source_reference': 'row 19',
                'notes': ['This is an estimate.'],
              }),
              200,
            );
          default:
            return http.Response('Not found', 404);
        }
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      MainApp(
        api: api,
        pickPhoto: () async => XFile.fromData(
          Uint8List.fromList([255, 216, 255, 0]),
          name: 'food.jpg',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select food photograph'));
    await tester.pumpAndSettle();
    expect(uploads, 1);
    expect(find.text('Prediction: chapati'), findsOneWidget);
    expect(find.text('80.0% model confidence'), findsOneWidget);
    // Step 2 (Confirm): portion entry & estimate button are NOT shown until confirmed.
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Estimate calories'), findsNothing);
    expect(requests, isEmpty);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    // Step 3 (Portion): prediction/confirm UI is replaced by focused portion input.
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    for (final invalid in ['0', '-1', 'hello', 'NaN', 'Infinity']) {
      await tester.enterText(find.byType(TextField), invalid);
      await tester.tap(find.text('Estimate calories'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter a positive weight'), findsOneWidget);
      expect(requests, isEmpty);
    }
    await tester.enterText(find.byType(TextField), '50');
    await tester.tap(find.text('Estimate calories'));
    await tester.pumpAndSettle();
    // Step 4 (Result): shows estimated calories and hides portion TextField.
    expect(find.text('Estimated calories: 129.5 kcal'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(requests.single, {
      'confirmed_food': 'chapati',
      'food_confirmed': true,
      'portion_grams': 50,
    });
    // Navigate back to Step 2 via Change Dish to correct via the backend-provided list.
    await tester.tap(find.byKey(const Key('editDishFromResultButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('biryani').last);
    await tester.pumpAndSettle();
    expect(find.text('Estimated calories: 129.5 kcal'), findsNothing);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Estimate calories'));
    await tester.pumpAndSettle();
    expect(find.text('Nutrition data unavailable'), findsOneWidget);
    expect(requests.last['confirmed_food'], 'biryani');
    // A newly selected photograph must clear confirmation and old results.
    await tester.tap(find.text('Select food photograph'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );
    expect(find.text('Nutrition data unavailable'), findsNothing);
  });

  testWidgets(
      'hides all other UI while photo is processing, then reveals steps sequentially',
      (tester) async {
    final predictCompleter = Completer<http.Response>();
    final api = ApiService(
      client: MockClient((request) async {
        if (request.url.path == '/classes') {
          return http.Response(
            jsonEncode({'classes': ['chapati'], 'count': 1}),
            200,
          );
        }
        if (request.url.path == '/predict') {
          return predictCompleter.future;
        }
        return http.Response('Not found', 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MainApp(
        api: api,
        pickPhoto: () async => XFile.fromData(
          Uint8List.fromList([255, 216, 255, 0]),
          name: 'chapati.jpg',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap Select Photo -> enters full-focus processing screen while /predict is pending.
    await tester.tap(find.byKey(const Key('selectPhoto')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('photoProcessingView')), findsOneWidget);
    expect(find.byKey(const Key('selectPhoto')), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Estimate calories'), findsNothing);
    expect(find.text('1. Photo'), findsNothing);

    // Complete /predict -> processing overlay disappears and Step 2 (Confirm) appears.
    predictCompleter.complete(
      http.Response(
        jsonEncode({
          'prediction': 'chapati',
          'confidence': 92.0,
          'needs_confirmation': true,
          'model_version': 'v2',
          'top3': [
            {'class': 'chapati', 'confidence': 92.0},
          ],
        }),
        200,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('photoProcessingView')), findsNothing);
    expect(find.text('Prediction: chapati'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsOneWidget);
    // Portion controls still hidden until user confirms the dish.
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Estimate calories'), findsNothing);
  });

  testWidgets('non-food image shows error and stays on photo step', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final api = ApiService(
      client: MockClient((request) async {
        switch (request.url.path) {
          case '/classes':
            return http.Response(
              jsonEncode({'classes': ['jalebi', 'chapati'], 'count': 2}),
              200,
            );
          case '/predict':
            return http.Response(
              jsonEncode({
                'prediction': 'jalebi',
                'confidence': 46.7,
                'needs_confirmation': true,
                'model_version': 'v2',
                'is_food': false,
                'rejection_reason':
                    "It's not a food item. Please change the image and upload a food photo.",
                'top3': [
                  {'class': 'jalebi', 'confidence': 46.7},
                  {'class': 'chapati', 'confidence': 22.9},
                ],
              }),
              200,
            );
          default:
            return http.Response('Not found', 404);
        }
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MainApp(
        api: api,
        pickPhoto: () async => XFile.fromData(
          Uint8List.fromList([255, 216, 255, 0]),
          name: 'roses.jpg',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('selectPhoto')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('error')), findsOneWidget);
    expect(
      find.text(
        "It's not a food item. Please change the image and upload a food photo.",
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Prediction:'), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.byKey(const Key('selectPhoto')), findsOneWidget);
  });

  testWidgets('user can reset or scan another photo without restarting app', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var scanCount = 0;
    final api = ApiService(
      client: MockClient((request) async {
        switch (request.url.path) {
          case '/classes':
            return http.Response(
              jsonEncode({'classes': ['biryani', 'samosa'], 'count': 2}),
              200,
            );
          case '/predict':
            scanCount++;
            final dish = scanCount == 1 ? 'biryani' : 'samosa';
            return http.Response(
              jsonEncode({
                'prediction': dish,
                'confidence': 88.0,
                'needs_confirmation': true,
                'model_version': 'v3',
                'is_food': true,
                'top3': [
                  {'class': dish, 'confidence': 88.0},
                ],
              }),
              200,
            );
          default:
            return http.Response('Not found', 404);
        }
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MainApp(
        api: api,
        pickPhoto: () async => XFile.fromData(
          Uint8List.fromList([255, 216, 255, 0]),
          name: 'meal_$scanCount.jpg',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Scan first photo -> Step 2 shows biryani
    await tester.tap(find.byKey(const Key('selectPhoto')));
    await tester.pumpAndSettle();
    expect(find.text('Prediction: biryani'), findsOneWidget);

    // Tap "Scan another meal" reset button -> returns cleanly to Step 1
    await tester.tap(find.byKey(const Key('scanNewPhotoResetButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Prediction:'), findsNothing);
    expect(find.byKey(const Key('selectPhoto')), findsOneWidget);

    // Scan second photo -> Step 2 shows samosa
    await tester.tap(find.byKey(const Key('selectPhoto')));
    await tester.pumpAndSettle();
    expect(find.text('Prediction: samosa'), findsOneWidget);

    // Tapping "1. Photo" step pill also resets back to Step 1 cleanly
    await tester.tap(find.byKey(const Key('scanStepPill_0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Prediction:'), findsNothing);
    expect(find.byKey(const Key('selectPhoto')), findsOneWidget);
  });

  testWidgets('connection error can be retried', (tester) async {
    var fail = true;
    final api = ApiService(
      client: MockClient((_) async {
        if (fail) throw http.ClientException('offline');
        return http.Response('{"classes":["chapati"],"count":1}', 200);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(MainApp(api: api));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot reach the backend'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry connection'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot reach the backend'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('selectPhoto')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'rejects low-confidence OOD prediction and server-flagged untrained items',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var call = 0;
      final api = ApiService(
        client: MockClient((request) async {
          switch (request.url.path) {
            case '/classes':
              return http.Response(
                jsonEncode({
                  'classes': ['biryani', 'ras_malai', 'chapati'],
                  'count': 3,
                }),
                200,
              );
            case '/predict':
              call++;
              if (call == 1) {
                // Legacy server without is_food returning 32.5% on a non-food lantern
                return http.Response(
                  jsonEncode({
                    'prediction': 'ras_malai',
                    'confidence': 32.5,
                    'needs_confirmation': true,
                    'model_version': 'v2',
                    'top3': [
                      {'class': 'ras_malai', 'confidence': 32.5},
                      {'class': 'biryani', 'confidence': 18.0},
                      {'class': 'chapati', 'confidence': 11.2},
                    ],
                  }),
                  200,
                );
              }
              // New server rejecting an untrained dish with an explicit reason
              return http.Response(
                jsonEncode({
                  'prediction': 'paratha',
                  'confidence': 41.0,
                  'needs_confirmation': true,
                  'model_version': 'v3',
                  'is_food': false,
                  'is_supported_dish': false,
                  'detected_subject': 'pizza',
                  'rejection_reason':
                      "Detected 'pizza', which is not among the 36 Pakistani dishes this model is trained on.",
                  'top3': [
                    {'class': 'paratha', 'confidence': 41.0},
                    {'class': 'naan', 'confidence': 20.0},
                    {'class': 'chapati', 'confidence': 10.0},
                  ],
                }),
                200,
              );
            default:
              return http.Response('Not found', 404);
          }
        }),
      );
      addTearDown(api.close);

      await tester.pumpWidget(
        MainApp(
          api: api,
          pickPhoto: () async => XFile.fromData(
            Uint8List.fromList([255, 216, 255, 0]),
            name: 'lantern.jpg',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Case 1: Legacy 32.5% OOD response must be rejected cleanly
      await tester.tap(find.byKey(const Key('selectPhoto')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Prediction:'), findsNothing);
      expect(find.textContaining('36 Pakistani dishes'), findsOneWidget);

      // Case 2: Explicit server rejection_reason must be shown
      await tester.tap(find.byKey(const Key('selectPhoto')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Prediction:'), findsNothing);
      expect(find.textContaining("Detected 'pizza'"), findsOneWidget);
    },
  );

  test('HTTP server failure has a readable message', () async {
    final api = ApiService(
      client: MockClient((_) async => http.Response('failed', 500)),
    );
    addTearDown(api.close);
    await expectLater(api.classes(), throwsA(isA<ApiException>()));
  });
}
