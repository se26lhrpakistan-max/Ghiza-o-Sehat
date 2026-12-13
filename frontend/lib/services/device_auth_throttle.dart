import 'dart:convert';
import 'dart:io';

/// Per-device authentication throttle.
///
/// Tracks failed auth attempts strictly on the local device so that if one
/// phone makes repeated failed attempts, ONLY that phone is paused for
/// [lockoutDuration] (10 minutes) — never other users or other phones.
class DeviceAuthThrottle {
  DeviceAuthThrottle({
    this.maxAttempts = 5,
    this.lockoutDuration = const Duration(minutes: 10),
    this.persistToDisk = true,
  });

  static final DeviceAuthThrottle instance = DeviceAuthThrottle();

  final int maxAttempts;
  final Duration lockoutDuration;
  final bool persistToDisk;

  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  bool _loadedFromDisk = false;

  int get failedAttempts => _failedAttempts;

  File? _stateFile() {
    if (!persistToDisk) return null;
    final candidates = <String>[
      if (Platform.isAndroid) ...[
        '/data/user/0/com.ghizaosehat.ghiza_o_sehat/files',
        '/data/data/com.ghizaosehat.ghiza_o_sehat/files',
        '/data/user/0/com.ghizaosehat.ghiza_o_sehat/cache',
      ],
      Directory.systemTemp.path,
    ];
    for (final dirPath in candidates) {
      try {
        final dir = Directory(dirPath);
        if (!dir.existsSync()) dir.createSync(recursive: true);
        return File(
          '$dirPath${Platform.pathSeparator}ghiza_device_auth_throttle.json',
        );
      } catch (_) {}
    }
    return null;
  }

  void _ensureLoaded() {
    if (_loadedFromDisk) return;
    _loadedFromDisk = true;
    final file = _stateFile();
    if (file == null || !file.existsSync()) return;
    try {
      final raw = jsonDecode(file.readAsStringSync());
      if (raw is Map<String, dynamic>) {
        _failedAttempts = (raw['failed_attempts'] as num?)?.toInt() ?? 0;
        final untilMs = (raw['locked_until_ms'] as num?)?.toInt();
        _lockedUntil = untilMs == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(untilMs);
      }
    } catch (_) {}
  }

  void _save() {
    final file = _stateFile();
    if (file == null) return;
    try {
      file.writeAsStringSync(
        jsonEncode({
          'failed_attempts': _failedAttempts,
          'locked_until_ms': _lockedUntil?.millisecondsSinceEpoch,
        }),
        flush: true,
      );
    } catch (_) {}
  }

  /// Returns the remaining cooldown on this device, or `null` if allowed.
  Duration? remainingLockout({DateTime? now}) {
    _ensureLoaded();
    final current = now ?? DateTime.now();
    if (_lockedUntil == null) return null;
    if (current.isBefore(_lockedUntil!)) {
      return _lockedUntil!.difference(current);
    }
    // Lockout expired — reset automatically.
    _failedAttempts = 0;
    _lockedUntil = null;
    _save();
    return null;
  }

  /// Records a failed attempt on this device. Once [maxAttempts] is reached,
  /// activates a [lockoutDuration] cooldown strictly on this device.
  Duration? recordFailure({DateTime? now}) {
    _ensureLoaded();
    final current = now ?? DateTime.now();
    final existing = remainingLockout(now: current);
    if (existing != null) return existing;

    _failedAttempts++;
    if (_failedAttempts >= maxAttempts) {
      _lockedUntil = current.add(lockoutDuration);
      _save();
      return lockoutDuration;
    }
    _save();
    return null;
  }

  /// Resets failed attempts and any lockout on this device.
  void reset() {
    _loadedFromDisk = true;
    _failedAttempts = 0;
    _lockedUntil = null;
    final file = _stateFile();
    if (file != null) {
      try {
        if (file.existsSync()) file.deleteSync();
      } catch (_) {}
    }
  }

  static String formatRemaining(Duration d) {
    final totalSeconds = d.inSeconds < 1 ? 1 : d.inSeconds;
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    if (mins == 0) return '${secs}s';
    return '${mins}m ${secs.toString().padLeft(2, '0')}s';
  }
}
