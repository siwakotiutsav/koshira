import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ForegroundProcessInfo {
  final int pid;
  final String exeName;
  final String windowTitle;

  const ForegroundProcessInfo({
    this.pid = 0,
    this.exeName = '',
    this.windowTitle = '',
  });

  bool get isEmpty => pid == 0 && exeName.isEmpty && windowTitle.isEmpty;
}

/// Cross-platform bridge to Koshira's native OS-level floating timer & system
/// Detox blocking overlays (`com.koshira.app/os_overlay`):
/// - **Android:** Foreground service (`KoshiraOverlayService`) + `SYSTEM_ALERT_WINDOW`
///   draggable floating timer pill + `KoshiraDetoxAccessibilityService` /
///   `UsageStatsManager` fullscreen 5-second countdown -> `GLOBAL_ACTION_HOME`.
/// - **Windows:** Frameless `WS_EX_TOPMOST` draggable floating timer window +
///   `GetForegroundWindow()` polling + fullscreen 5-second countdown -> process termination.
class OsOverlayBridge {
  static const MethodChannel _channel =
      MethodChannel('com.koshira.app/os_overlay');

  static void setOnWindowMinimizedChanged(
    void Function(bool minimized)? onChanged,
  ) {
    if (onChanged == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWindowMinimizedChanged') {
        onChanged(call.arguments == true);
      }
    });
  }

  static Future<bool> hasOverlayPermission() async {
    if (kIsWeb) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('hasOverlayPermission');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestOverlayPermission() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('requestOverlayPermission');
    } catch (_) {}
  }

  /// Opens Android App Info (`ACTION_APPLICATION_DETAILS_SETTINGS`) so users
  /// on Android 13+ can tap ⋮ → "Allow restricted settings" if Play Protect
  /// blocks "Display over other apps".
  static Future<void> openAppInfoSettings() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('openAppInfoSettings');
    } catch (_) {}
  }

  static Future<bool> hasDetoxAccessPermission() async {
    if (kIsWeb) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('hasDetoxAccessPermission');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestUsageStatsPermission() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('requestUsageStatsPermission');
    } catch (_) {}
  }

  static Future<void> requestAccessibilityPermission() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('requestAccessibilityPermission');
    } catch (_) {}
  }

  static Future<bool> showFloatingTimer({
    required String timeText,
    required String label,
  }) async {
    if (kIsWeb) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('showFloatingTimer', {
        'timeText': timeText,
        'label': label,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> updateFloatingTimer({
    required String timeText,
    required String label,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('updateFloatingTimer', {
        'timeText': timeText,
        'label': label,
      });
    } catch (_) {}
  }

  static Future<void> hideFloatingTimer() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('hideFloatingTimer');
    } catch (_) {}
  }

  /// Syncs active Detox blocklist to Android native SharedPreferences & service
  /// so background blocking triggers immediately even when Koshira is backgrounded.
  static Future<void> syncDetoxNativeConfig({
    required bool active,
    required List<String> blockedTokens,
    required String goal,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('syncDetoxNativeConfig', {
        'active': active,
        'blockedTokens': blockedTokens,
        'goal': goal,
      });
    } catch (_) {}
  }

  /// Windows native foreground window check (process PID, executable name, window title).
  static Future<ForegroundProcessInfo> getForegroundProcessInfo() async {
    if (kIsWeb) return const ForegroundProcessInfo();
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getForegroundProcessInfo',
      );
      if (raw == null) return const ForegroundProcessInfo();
      return ForegroundProcessInfo(
        pid: (raw['pid'] as num?)?.toInt() ?? 0,
        exeName: (raw['exeName'] ?? '').toString(),
        windowTitle: (raw['windowTitle'] ?? '').toString(),
      );
    } catch (_) {
      return const ForegroundProcessInfo();
    }
  }

  /// Launches the native OS-level fullscreen 5-second Detox countdown overlay
  /// (Android: returns to Home via GLOBAL_ACTION_HOME; Windows: closes blocked PID).
  static Future<bool> showDetoxCountdownAndKill({
    int pid = 0,
    required String targetName,
    required String message,
    int countdownSeconds = 5,
  }) async {
    if (kIsWeb) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'showDetoxCountdownAndKill',
        {
          'pid': pid,
          'targetName': targetName,
          'message': message,
          'countdownSeconds': countdownSeconds,
        },
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> hideDetoxOverlay() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('hideDetoxOverlay');
    } catch (_) {}
  }
}
