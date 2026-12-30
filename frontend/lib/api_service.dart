import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import 'services/weekly_summary_service.dart';

const Map<String, String> kAiLanguageLabels = {
  'en': 'English',
  'ur': 'اردو',
  'roman_ur': 'Roman Urdu',
};

String normalizeAiLanguage(String? language) {
  if (language != null && kAiLanguageLabels.containsKey(language)) {
    return language;
  }
  return 'en';
}

class MealExplanation {
  const MealExplanation({
    required this.food,
    required this.language,
    required this.groundedOnDatabase,
    required this.summary,
    required this.healthierAlternatives,
    required this.portionTip,
    required this.disclaimer,
    required this.model,
  });

  final String food;
  final String language;
  final bool groundedOnDatabase;
  final String summary;
  final List<String> healthierAlternatives;
  final String portionTip;
  final String disclaimer;
  final String model;

  factory MealExplanation.fromJson(Map<String, dynamic> json) {
    final rawAlts = json['healthier_alternatives'];
    return MealExplanation(
      food: (json['food'] as String?) ?? '',
      language: (json['language'] as String?) ?? 'en',
      groundedOnDatabase: (json['grounded_on_database'] as bool?) ?? false,
      summary: (json['summary'] as String?) ?? '',
      healthierAlternatives: rawAlts is List
          ? rawAlts.whereType<String>().toList()
          : const [],
      portionTip: (json['portion_tip'] as String?) ?? '',
      disclaimer: (json['disclaimer'] as String?) ?? '',
      model: (json['model'] as String?) ?? '',
    );
  }
}

class WeeklyNarrative {
  const WeeklyNarrative({
    required this.language,
    required this.headline,
    required this.highlights,
    required this.nextWeekFocus,
    required this.disclaimer,
    required this.model,
  });

  final String language;
  final String headline;
  final List<String> highlights;
  final String nextWeekFocus;
  final String disclaimer;
  final String model;

  factory WeeklyNarrative.fromJson(Map<String, dynamic> json) {
    final rawHighlights = json['highlights'];
    return WeeklyNarrative(
      language: (json['language'] as String?) ?? 'en',
      headline: (json['headline'] as String?) ?? '',
      highlights: rawHighlights is List
          ? rawHighlights.whereType<String>().toList()
          : const [],
      nextWeekFocus: (json['next_week_focus'] as String?) ?? '',
      disclaimer: (json['disclaimer'] as String?) ?? '',
      model: (json['model'] as String?) ?? '',
    );
  }
}

class WellnessChatTurn {
  const WellnessChatTurn({required this.role, required this.content});

  final String role;
  final String content;

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

class RecentMealSummaryItem {
  const RecentMealSummaryItem({
    required this.food,
    this.portionGrams,
    this.calories,
    this.nutritionStatus,
  });

  final String food;
  final double? portionGrams;
  final double? calories;
  final String? nutritionStatus;

  Map<String, dynamic> toJson() => {
        'food': food,
        if (portionGrams != null) 'portion_grams': portionGrams,
        if (calories != null) 'calories': calories,
        if (nutritionStatus != null) 'nutrition_status': nutritionStatus,
      };
}

class WellnessChatReply {
  const WellnessChatReply({
    required this.language,
    required this.reply,
    required this.suggestedFollowUps,
    required this.disclaimer,
    required this.model,
  });

  final String language;
  final String reply;
  final List<String> suggestedFollowUps;
  final String disclaimer;
  final String model;

  factory WellnessChatReply.fromJson(Map<String, dynamic> json) {
    final rawFollowUps = json['suggested_follow_ups'];
    return WellnessChatReply(
      language: (json['language'] as String?) ?? 'en',
      reply: (json['reply'] as String?) ?? '',
      suggestedFollowUps: rawFollowUps is List
          ? rawFollowUps.whereType<String>().toList()
          : const [],
      disclaimer: (json['disclaimer'] as String?) ?? '',
      model: (json['model'] as String?) ?? '',
    );
  }
}

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ApiService {
  ApiService({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _activeBaseUrl = _normalizeUrl(baseUrl ?? defaultUrl),
        _isCustomUrl = baseUrl != null;

  static const localUsbUrl = 'http://127.0.0.1:8000';

  static const cloudUrl =
      'https://ghiza-o-sehat-api.kindcoast-f3b20d81.centralindia.azurecontainerapps.io';

  static const defaultUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: localUsbUrl,
  );

  static const List<String> fallbackUrls = [
    localUsbUrl,
    cloudUrl,
    'http://192.168.1.7:8000',
    'http://10.0.2.2:8000',
  ];

  String _activeBaseUrl;
  bool _isCustomUrl;
  final http.Client _client;

  String get baseUrl => _activeBaseUrl;
  bool get isCustomUrl => _isCustomUrl;
  bool get _isRemoteHttpsUrl =>
      _activeBaseUrl.toLowerCase().startsWith('https://');

  static String _normalizeUrl(String url) =>
      url.trim().replaceAll(RegExp(r'/+$'), '');

  void setBaseUrl(String url) {
    final cleaned = _normalizeUrl(url);
    if (cleaned.isEmpty) return;
    _activeBaseUrl = cleaned;
    _isCustomUrl = true;
  }

  void resetAutoDiscovery() {
    _activeBaseUrl = _normalizeUrl(defaultUrl);
    _isCustomUrl = false;
  }

  Uri _uri(String path) => Uri.parse('${_normalizeUrl(_activeBaseUrl)}$path');

  Future<Map<String, dynamic>> _request(
    Future<http.Response> Function() send, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    try {
      final response = await send().timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final detail = (response.statusCode == 502 || response.statusCode == 503)
            ? _extractErrorDetail(response.body)
            : null;
        throw ApiException(switch (response.statusCode) {
          400 =>
            'The photo could not be read. Choose a JPEG, PNG or WebP image.',
          413 => 'The photo is too large. Choose an image smaller than 10 MB.',
          422 =>
            'Check the selected food and enter a positive weight in grams.',
          502 || 503 =>
            detail ??
                'The AI service is currently unavailable. Please try again.',
          _ => 'The server could not complete the request. Please try again.',
        });
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } on TimeoutException {
      throw ApiException(
        'Cannot reach the backend. The request timed out — check that the server is running.',
      );
    } on http.ClientException {
      throw ApiException(
        'Cannot reach the backend. Check that it is running and the API address is correct.',
      );
    } on FormatException {
      throw ApiException('The backend returned an unreadable response.');
    }
  }

  Future<Map<String, dynamic>> health() async {
    try {
      return await _request(
        () => _client.get(_uri('/health')),
        timeout: _isRemoteHttpsUrl
            ? const Duration(seconds: 30)
            : const Duration(seconds: 4),
      );
    } on ApiException catch (e) {
      if (e.message.contains('Cannot reach the backend') && !_isCustomUrl) {
        for (final candidate in fallbackUrls) {
          if (candidate == _activeBaseUrl) continue;
          try {
            final testUri = Uri.parse('${_normalizeUrl(candidate)}/health');
            final isHttps = candidate.toLowerCase().startsWith('https://');
            final response = await _client.get(testUri).timeout(
                  isHttps
                      ? const Duration(seconds: 25)
                      : const Duration(seconds: 2),
                );
            if (response.statusCode == 200) {
              _activeBaseUrl = candidate;
              return jsonDecode(response.body) as Map<String, dynamic>;
            }
          } catch (_) {
            // Try next fallback candidate.
          }
        }
      }
      rethrow;
    }
  }

  Future<List<String>> classes() async {
    try {
      final data = await _request(
        () => _client.get(_uri('/classes')),
        timeout: _isRemoteHttpsUrl
            ? const Duration(seconds: 30)
            : const Duration(seconds: 8),
      );
      return List<String>.from(data['classes'] as List);
    } on ApiException catch (e) {
      if (e.message.contains('Cannot reach the backend') && !_isCustomUrl) {
        for (final candidate in fallbackUrls) {
          if (candidate == _activeBaseUrl) continue;
          try {
            final testUri = Uri.parse('${_normalizeUrl(candidate)}/classes');
            final isHttps = candidate.toLowerCase().startsWith('https://');
            final response = await _client.get(testUri).timeout(
                  isHttps
                      ? const Duration(seconds: 25)
                      : const Duration(seconds: 2),
                );
            if (response.statusCode == 200) {
              _activeBaseUrl = candidate;
              final data = jsonDecode(response.body) as Map<String, dynamic>;
              return List<String>.from(data['classes'] as List);
            }
          } catch (_) {
            // Keep trying remaining candidates.
          }
        }
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> predict(XFile photo) async {
    if (await photo.length() > 10 * 1024 * 1024) {
      throw ApiException(
        'The photo is too large. Choose an image smaller than 10 MB.',
      );
    }
    final bytes = await photo.readAsBytes();
    // Identify bytes rather than trusting a gallery filename or extension.
    final String subtype;
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      subtype = 'jpeg';
    } else if (bytes.length >= 8 &&
        bytes.take(8).join(',') == '137,80,78,71,13,10,26,10') {
      subtype = 'png';
    } else if (bytes.length >= 12 &&
        ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
        ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP') {
      subtype = 'webp';
    } else {
      throw ApiException('Choose a JPEG, PNG or WebP photo.');
    }
    final request = http.MultipartRequest('POST', _uri('/predict'))
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: 'meal.$subtype',
          contentType: MediaType('image', subtype),
        ),
      );
    return _request(
      () async => http.Response.fromStream(await _client.send(request)),
    );
  }

  Future<Map<String, dynamic>> estimate(String food, double grams) {
    return _request(
      () => _client.post(
        _uri('/estimate-calories'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'confirmed_food': food,
          'food_confirmed': true,
          'portion_grams': grams,
        }),
      ),
    );
  }

  String? _extractErrorDetail(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
      }
    } catch (_) {}
    return null;
  }

  String _formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<Map<String, dynamic>> _postAiJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    Future<Map<String, dynamic>> sendOnce() => _request(
          () => _client.post(
            _uri(path),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          ),
          timeout: const Duration(seconds: 45),
        );

    try {
      return await sendOnce();
    } on ApiException catch (e) {
      if (e.message.contains('Cannot reach the backend') && !_isCustomUrl) {
        await health();
        return await sendOnce();
      }
      rethrow;
    }
  }

  Future<MealExplanation> explainMeal({
    required String food,
    required double portionGrams,
    double? estimatedCalories,
    double? kcalPer100g,
    required String nutritionStatus,
    String? source,
    String? portionContext,
    String language = 'en',
  }) async {
    final data = await _postAiJson('/explain-meal', {
      'food': food,
      'portion_grams': portionGrams,
      if (estimatedCalories != null) 'estimated_calories': estimatedCalories,
      if (kcalPer100g != null) 'kcal_per_100g': kcalPer100g,
      'nutrition_status': nutritionStatus,
      if (source != null) 'source': source,
      if (portionContext != null) 'portion_context': portionContext,
      'language': normalizeAiLanguage(language),
    });
    return MealExplanation.fromJson(data);
  }

  Future<WeeklyNarrative> weeklyExplanation({
    required WeeklySummary summary,
    String language = 'en',
  }) async {
    final data = await _postAiJson('/weekly-explanation', {
      'weekly_summary': {
        'window_start': _formatIsoDate(summary.windowStart),
        'window_end': _formatIsoDate(summary.windowEnd),
        'total_meals': summary.totalMeals,
        'estimated_meals_count': summary.estimatedMealsCount,
        'unavailable_meals_count': summary.unavailableMealsCount,
        'total_calories': summary.totalCalories,
        'total_grams': summary.totalGrams,
        'active_days_count': summary.activeDaysCount,
        'estimated_days_count': summary.estimatedDaysCount,
        'average_daily_calories_active': summary.averageDailyCaloriesActive,
        'average_daily_calories_window': summary.averageDailyCaloriesWindow,
        'min_daily_calories': summary.minDailyCalories,
        'max_daily_calories': summary.maxDailyCalories,
        'variety_count': summary.varietyCount,
        'most_frequent_foods': summary.mostFrequentFoods
            .map(
              (f) => {
                'food': f.food,
                'count': f.count,
                'share_percent': f.sharePercent,
                'total_grams': f.totalGrams,
                'total_calories': f.totalCalories,
              },
            )
            .toList(),
        'daily_breakdown': summary.dailyBreakdown
            .map(
              (d) => {
                'date': _formatIsoDate(d.date),
                'meal_count': d.mealCount,
                'estimated_meal_count': d.estimatedMealCount,
                'unavailable_meal_count': d.unavailableMealCount,
                'total_calories': d.totalCalories,
                'total_grams': d.totalGrams,
              },
            )
            .toList(),
      },
      'language': normalizeAiLanguage(language),
    });
    return WeeklyNarrative.fromJson(data);
  }

  Future<WellnessChatReply> chat({
    required String message,
    List<WellnessChatTurn> history = const [],
    List<RecentMealSummaryItem> recentMeals = const [],
    String language = 'en',
  }) async {
    final data = await _postAiJson('/chat', {
      'message': message,
      'history': history.map((turn) => turn.toJson()).toList(),
      'recent_meals': recentMeals.map((meal) => meal.toJson()).toList(),
      'language': normalizeAiLanguage(language),
    });
    return WellnessChatReply.fromJson(data);
  }

  void close() => _client.close();
}
