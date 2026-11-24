import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

class MealServiceException implements Exception {
  const MealServiceException(this.message);
  final String message;

  @override
  String toString() => message;
}

class MealLog {
  const MealLog({
    required this.id,
    required this.confirmedFood,
    required this.portionGrams,
    this.calories,
    this.nutritionStatus = 'estimated',
    this.kcalPer100g,
    this.sourceName,
    this.sourceReference,
    required this.createdAt,
    required this.predictedClass,
    required this.predictionConfidence,
    this.top3 = const [],
    this.preparationContext = const {},
    this.imagePath,
    this.confirmedFoodId,
  });

  final String id;
  final String confirmedFood;
  final double portionGrams;
  final double? calories;
  final String nutritionStatus;
  final double? kcalPer100g;
  final String? sourceName;
  final String? sourceReference;
  final DateTime createdAt;
  final String predictedClass;
  final double predictionConfidence;
  final List<dynamic> top3;
  final Map<String, dynamic> preparationContext;
  final String? imagePath;
  final String? confirmedFoodId;

  bool get hasCalories => nutritionStatus == 'estimated' && calories != null;

  String? get portionContextLabel =>
      preparationContext['portion_label'] as String?;

  factory MealLog.fromJson(Map<String, dynamic> json) {
    final rawCalories = (json['calories'] as num?)?.toDouble();
    final rawStatus = (json['nutrition_status'] as String?) ??
        (rawCalories != null ? 'estimated' : 'unavailable');
    final parsedCalories = rawStatus == 'unavailable' ? null : rawCalories;
    final rawContext = json['preparation_context'];

    return MealLog(
      id: json['id'] as String,
      confirmedFood: json['confirmed_food'] as String,
      portionGrams: (json['portion_grams'] as num).toDouble(),
      calories: parsedCalories,
      nutritionStatus: rawStatus,
      kcalPer100g: (json['kcal_per_100g'] as num?)?.toDouble(),
      sourceName: json['source_name'] as String?,
      sourceReference: json['source_reference'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      predictedClass: json['predicted_class'] as String? ?? '',
      predictionConfidence:
          (json['prediction_confidence'] as num?)?.toDouble() ?? 0.0,
      top3: (json['top3'] as List<dynamic>?) ?? const [],
      preparationContext: rawContext is Map<String, dynamic>
          ? rawContext
          : rawContext is Map
              ? Map<String, dynamic>.from(rawContext)
              : const {},
      imagePath: json['image_path'] as String?,
      confirmedFoodId: json['confirmed_food_id'] as String?,
    );
  }
}

abstract class MealService {
  const MealService();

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
  });

  Future<MealLog> updateMealLog({
    required String id,
    required String confirmedFood,
    required double portionGrams,
    double? calories,
    required String nutritionStatus,
    double? kcalPer100g,
    String? sourceName,
    String? sourceReference,
    Map<String, dynamic>? preparationContext,
  });

  Future<List<MealLog>> getMealLogs(String userId);

  Future<void> deleteMealLog(String id, {String? imagePath});

  Future<String?> getThumbnailUrl(String imagePath);
}

class SupabaseMealService extends MealService {
  SupabaseMealService([sb.SupabaseClient? client]) : _client = client;

  final sb.SupabaseClient? _client;

  sb.SupabaseClient get client => _client ?? sb.Supabase.instance.client;

  Future<String?> _lookupFoodId(String canonicalName) async {
    try {
      final row = await client
          .from('foods')
          .select('id')
          .eq('canonical_name', canonicalName)
          .maybeSingle();
      return row?['id'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _uploadThumbnail(
    String userId,
    Uint8List imageBytes,
    String? mimeType,
  ) async {
    if (imageBytes.isEmpty || imageBytes.length > 2 * 1024 * 1024) {
      return null;
    }
    try {
      final resolvedMime = (mimeType ?? 'image/jpeg').toLowerCase();
      final ext = switch (resolvedMime) {
        'image/png' => 'png',
        'image/webp' => 'webp',
        _ => 'jpg',
      };
      final path = '$userId/${DateTime.now().millisecondsSinceEpoch}.$ext';
      await client.storage.from('meal-images').uploadBinary(
            path,
            imageBytes,
            fileOptions: sb.FileOptions(contentType: resolvedMime, upsert: true),
          );
      return path;
    } catch (_) {
      // Optional thumbnail storage must never block meal logging.
      return null;
    }
  }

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
  }) async {
    final foodId = await _lookupFoodId(confirmedFood);
    final imagePath = (imageBytes != null && imageBytes.isNotEmpty)
        ? await _uploadThumbnail(userId, imageBytes, imageMimeType)
        : null;

    final effectiveCalories = nutritionStatus == 'estimated' ? calories : null;
    final payload = <String, dynamic>{
      'user_id': userId,
      'confirmed_food_id': foodId,
      'confirmed_food': confirmedFood,
      'portion_grams': portionGrams,
      'calories': effectiveCalories,
      'nutrition_status': nutritionStatus,
      'kcal_per_100g': nutritionStatus == 'estimated' ? kcalPer100g : null,
      'source_name': sourceName,
      'source_reference': sourceReference,
      'predicted_class': predictedClass ?? confirmedFood,
      'prediction_confidence': predictionConfidence ?? 100.0,
      'top3': top3 ?? const [],
      'preparation_context': preparationContext ?? const {},
      if (imagePath != null) 'image_path': imagePath,
    };

    try {
      final row = await client
          .from('meal_logs')
          .insert(payload)
          .select()
          .single();
      return MealLog.fromJson(row);
    } on sb.PostgrestException catch (error) {
      if (error.code == '23502' && nutritionStatus == 'unavailable') {
        try {
          payload['calories'] = 0;
          final row = await client
              .from('meal_logs')
              .insert(payload)
              .select()
              .single();
          return MealLog.fromJson(row);
        } catch (retryError) {
          throw MealServiceException('Could not save meal log: $retryError');
        }
      }
      throw MealServiceException('Could not save meal log: ${error.message}');
    } catch (error) {
      throw MealServiceException('Could not save meal log: $error');
    }
  }

  @override
  Future<MealLog> updateMealLog({
    required String id,
    required String confirmedFood,
    required double portionGrams,
    double? calories,
    required String nutritionStatus,
    double? kcalPer100g,
    String? sourceName,
    String? sourceReference,
    Map<String, dynamic>? preparationContext,
  }) async {
    final foodId = await _lookupFoodId(confirmedFood);
    final effectiveCalories = nutritionStatus == 'estimated' ? calories : null;
    final payload = <String, dynamic>{
      'confirmed_food_id': foodId,
      'confirmed_food': confirmedFood,
      'portion_grams': portionGrams,
      'calories': effectiveCalories,
      'nutrition_status': nutritionStatus,
      'kcal_per_100g': nutritionStatus == 'estimated' ? kcalPer100g : null,
      'source_name': sourceName,
      'source_reference': sourceReference,
      if (preparationContext != null)
        'preparation_context': preparationContext,
    };

    try {
      final row = await client
          .from('meal_logs')
          .update(payload)
          .eq('id', id)
          .select()
          .single();
      return MealLog.fromJson(row);
    } on sb.PostgrestException catch (error) {
      if (error.code == '23502' && nutritionStatus == 'unavailable') {
        try {
          payload['calories'] = 0;
          final row = await client
              .from('meal_logs')
              .update(payload)
              .eq('id', id)
              .select()
              .single();
          return MealLog.fromJson(row);
        } catch (retryError) {
          throw MealServiceException('Could not update meal log: $retryError');
        }
      }
      throw MealServiceException('Could not update meal log: ${error.message}');
    } catch (error) {
      throw MealServiceException('Could not update meal log: $error');
    }
  }

  @override
  Future<List<MealLog>> getMealLogs(String userId) async {
    try {
      final response = await client
          .from('meal_logs')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      return (response as List)
          .map((row) => MealLog.fromJson(row as Map<String, dynamic>))
          .toList();
    } on sb.PostgrestException catch (error) {
      throw MealServiceException('Failed to load meal history: ${error.message}');
    } catch (error) {
      throw MealServiceException('Failed to load meal history: $error');
    }
  }

  @override
  Future<void> deleteMealLog(String id, {String? imagePath}) async {
    try {
      await client.from('meal_logs').delete().eq('id', id);
      if (imagePath != null && imagePath.isNotEmpty) {
        try {
          await client.storage.from('meal-images').remove([imagePath]);
        } catch (_) {
          // Best-effort storage cleanup.
        }
      }
    } on sb.PostgrestException catch (error) {
      throw MealServiceException('Could not delete meal log: ${error.message}');
    } catch (error) {
      throw MealServiceException('Could not delete meal log: $error');
    }
  }

  @override
  Future<String?> getThumbnailUrl(String imagePath) async {
    if (imagePath.isEmpty) return null;
    try {
      return await client.storage
          .from('meal-images')
          .createSignedUrl(imagePath, 3600);
    } catch (_) {
      return null;
    }
  }
}

class MockMealService extends MealService {
  MockMealService({List<MealLog>? initialLogs})
      : _logs = List.of(initialLogs ?? []);

  final List<MealLog> _logs;

  List<MealLog> get currentLogs => List.unmodifiable(_logs);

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
  }) async {
    final created = MealLog(
      id: 'mock-${DateTime.now().microsecondsSinceEpoch}',
      confirmedFood: confirmedFood,
      portionGrams: portionGrams,
      calories: nutritionStatus == 'estimated' ? calories : null,
      nutritionStatus: nutritionStatus,
      kcalPer100g: nutritionStatus == 'estimated' ? kcalPer100g : null,
      sourceName: sourceName,
      sourceReference: sourceReference,
      createdAt: DateTime.now(),
      predictedClass: predictedClass ?? confirmedFood,
      predictionConfidence: predictionConfidence ?? 100.0,
      top3: top3 ?? const [],
      preparationContext: preparationContext ?? const {},
    );
    _logs.insert(0, created);
    return created;
  }

  @override
  Future<MealLog> updateMealLog({
    required String id,
    required String confirmedFood,
    required double portionGrams,
    double? calories,
    required String nutritionStatus,
    double? kcalPer100g,
    String? sourceName,
    String? sourceReference,
    Map<String, dynamic>? preparationContext,
  }) async {
    final index = _logs.indexWhere((log) => log.id == id);
    if (index == -1) {
      throw const MealServiceException('Meal log entry not found.');
    }
    final old = _logs[index];
    final updated = MealLog(
      id: old.id,
      confirmedFood: confirmedFood,
      portionGrams: portionGrams,
      calories: nutritionStatus == 'estimated' ? calories : null,
      nutritionStatus: nutritionStatus,
      kcalPer100g: nutritionStatus == 'estimated' ? kcalPer100g : null,
      sourceName: sourceName,
      sourceReference: sourceReference,
      createdAt: old.createdAt,
      predictedClass: old.predictedClass,
      predictionConfidence: old.predictionConfidence,
      top3: old.top3,
      preparationContext: preparationContext ?? old.preparationContext,
      imagePath: old.imagePath,
      confirmedFoodId: old.confirmedFoodId,
    );
    _logs[index] = updated;
    return updated;
  }

  @override
  Future<List<MealLog>> getMealLogs(String userId) async {
    return List.unmodifiable(_logs);
  }

  @override
  Future<void> deleteMealLog(String id, {String? imagePath}) async {
    _logs.removeWhere((log) => log.id == id);
  }

  @override
  Future<String?> getThumbnailUrl(String imagePath) async => null;
}
