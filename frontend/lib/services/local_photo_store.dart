import 'dart:io';
import 'dart:typed_data';

/// On-device local photo cache for displaying the user's real uploaded food
/// photographs on Home, History, and Result cards without uploading them to
/// the cloud unless the user explicitly opts in via "Save meal photo privately".
class LocalMealPhotoStore {
  LocalMealPhotoStore._();

  static final Map<String, Uint8List> _byLogId = {};
  static final Map<String, Uint8List> _byFood = {};

  static String _sanitizeKey(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '_');

  static Directory? _cacheDir() {
    final candidates = <String>[
      if (Platform.isAndroid) ...[
        '/data/user/0/com.ghizaosehat.ghiza_o_sehat/files/ghiza_meal_photos',
        '/data/data/com.ghizaosehat.ghiza_o_sehat/files/ghiza_meal_photos',
        '/data/user/0/com.ghizaosehat.ghiza_o_sehat/cache/ghiza_meal_photos',
      ],
      '${Directory.systemTemp.path}${Platform.pathSeparator}ghiza_meal_photos',
    ];
    for (final path in candidates) {
      try {
        final dir = Directory(path);
        if (!dir.existsSync()) {
          dir.createSync(recursive: true);
        }
        return dir;
      } catch (_) {
        // Try next writable directory.
      }
    }
    return null;
  }

  /// Stores the real uploaded photo bytes locally for a saved meal log ID
  /// and its confirmed food name.
  static void saveForLog(String logId, String foodName, Uint8List? bytes) {
    if (bytes == null || bytes.length <= 100) return;
    final copy = Uint8List.fromList(bytes);
    _byLogId[logId] = copy;
    final foodKey = _sanitizeKey(foodName);
    _byFood[foodKey] = copy;

    final dir = _cacheDir();
    if (dir == null) return;
    try {
      File('${dir.path}${Platform.pathSeparator}log_${_sanitizeKey(logId)}.img')
          .writeAsBytesSync(copy, flush: true);
      File('${dir.path}${Platform.pathSeparator}food_$foodKey.img')
          .writeAsBytesSync(copy, flush: true);
    } catch (_) {
      // Best-effort local disk cache; in-memory cache still works.
    }
  }

  /// Stores the real uploaded photo bytes locally for a recognized dish name
  /// even before the user taps Save.
  static void saveForFood(String foodName, Uint8List? bytes) {
    if (bytes == null || bytes.length <= 100) return;
    final copy = Uint8List.fromList(bytes);
    final foodKey = _sanitizeKey(foodName);
    _byFood[foodKey] = copy;

    final dir = _cacheDir();
    if (dir == null) return;
    try {
      File('${dir.path}${Platform.pathSeparator}food_$foodKey.img')
          .writeAsBytesSync(copy, flush: true);
    } catch (_) {
      // Best-effort local disk cache.
    }
  }

  /// Retrieves locally cached photo bytes for a specific meal log ID.
  static Uint8List? getForLog(String logId) {
    final mem = _byLogId[logId];
    if (mem != null && mem.length > 100) return mem;

    final dir = _cacheDir();
    if (dir == null) return null;
    try {
      final file = File(
        '${dir.path}${Platform.pathSeparator}log_${_sanitizeKey(logId)}.img',
      );
      if (file.existsSync()) {
        final bytes = file.readAsBytesSync();
        if (bytes.length > 100) {
          _byLogId[logId] = bytes;
          return bytes;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Retrieves locally cached photo bytes for a food class name.
  static Uint8List? getForFood(String foodName) {
    final foodKey = _sanitizeKey(foodName);
    final mem = _byFood[foodKey];
    if (mem != null && mem.length > 100) return mem;

    final dir = _cacheDir();
    if (dir == null) return null;
    try {
      final file = File(
        '${dir.path}${Platform.pathSeparator}food_$foodKey.img',
      );
      if (file.existsSync()) {
        final bytes = file.readAsBytesSync();
        if (bytes.length > 100) {
          _byFood[foodKey] = bytes;
          return bytes;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Clears in-memory cache (primarily for unit tests).
  static void clearMemory() {
    _byLogId.clear();
    _byFood.clear();
  }
}
