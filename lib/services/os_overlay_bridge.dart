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

class NativeOverlayPermissions {
  final bool overlayGranted;
  final bool detoxAccessGranted;
  final bool deviceAdminActive;
  final bool installPackagesGranted;
  final bool batteryUnrestricted;

  const NativeOverlayPermissions({
    this.overlayGranted = false,
    this.detoxAccessGranted = false,
    this.deviceAdminActive = false,
    this.installPackagesGranted = false,
    this.batteryUnrestricted = true,
  });
}

/// Cross-platform bridge to Koshira's native OS-level floating timer,
/// Hard Lock Mode Allowlist blocker, Windows global Ctrl+Shift+K Quick-Add
/// popup, and Android Device Admin anti-uninstall protection.
class OsOverlayBridge {
  static const MethodChannel _channel =
      MethodChannel('com.koshira.app/os_overlay');

  static void Function(bool minimized)? _onWindowMinimizedChanged;
  static void Function(NativeOverlayPermissions perms)? _onPermissionsChanged;
  static void Function(String rawTaskText)? _onQuickAddSubmitted;
  static VoidCallback? _onQuickAddVoiceRequested;

  static void _ensureHandlerRegistered() {
    if (_onWindowMinimizedChanged == null &&
        _onPermissionsChanged == null &&
        _onQuickAddSubmitted == null &&
        _onQuickAddVoiceRequested == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWindowMinimizedChanged') {
        _onWindowMinimizedChanged?.call(call.arguments == true);
      } else if (call.method == 'onPermissionsChanged' && call.arguments is Map) {
        final map = call.arguments as Map;
        _onPermissionsChanged?.call(
          NativeOverlayPermissions(
            overlayGranted: map['overlay'] == true,
            detoxAccessGranted: map['detoxAccess'] == true,
            deviceAdminActive: map['deviceAdmin'] == true,
            installPackagesGranted: map['installPackages'] == true,
            batteryUnrestricted: map['batteryUnrestricted'] != false,
          ),
        );
      } else if (call.method == 'onQuickAddSubmitted' && call.arguments is String) {
        _onQuickAddSubmitted?.call(call.arguments as String);
      } else if (call.method == 'onQuickAddVoiceRequested') {
        _onQuickAddVoiceRequested?.call();
      }
    });
  }

  static bool get _isWindows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  static void setOnQuickAddCallbacks({
    void Function(String rawTaskText)? onSubmitted,
    VoidCallback? onVoiceRequested,
  }) {
    _onQuickAddSubmitted = onSubmitted;
    _onQuickAddVoiceRequested = onVoiceRequested;
    if (_isWindows) _ensureHandlerRegistered();
  }

  static Future<void> showWindowsQuickAddPopup() async {
    if (!_isWindows) return;
    try {
      await _channel.invokeMethod<bool>('showQuickAddPopup');
    } catch (_) {}
  }

  static void setOnWindowMinimizedChanged(
    void Function(bool minimized)? onChanged,
  ) {
    _onWindowMinimizedChanged = onChanged;
    _ensureHandlerRegistered();
  }

  static void setOnPermissionsChanged(
    void Function(NativeOverlayPermissions perms)? onChanged,
  ) {
    _onPermissionsChanged = onChanged;
    _ensureHandlerRegistered();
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

  static Future<bool> requestOverlayPermission() async {
    if (kIsWeb) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('requestOverlayPermission');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android App Info (`ACTION_APPLICATION_DETAILS_SETTINGS`) so users
  /// on Android 13+/14+ can tap ⋮ → "Allow restricted settings" before granting
  /// Display over other apps or Accessibility.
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

  static Future<bool> isDeviceAdminActive() async {
    if (kIsWeb) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('isDeviceAdminActive');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestDeviceAdmin() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('requestDeviceAdmin');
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

  /// Syncs active Detox / Hard Lock configuration (allowlist mode, allowed apps,
  /// blocked tokens, active Hard Lock schedule flag) to Android native prefs.
  static Future<void> syncDetoxNativeConfig({
    required bool active,
    required bool allowlistMode,
    required List<String> allowedApps,
    required List<String> blockedTokens,
    required bool hardLockActive,
    required String goal,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('syncDetoxNativeConfig', {
        'active': active,
        'allowlistMode': allowlistMode,
        'allowedApps': allowedApps,
        'blockedTokens': blockedTokens,
        'hardLockActive': hardLockActive,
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

  /// Launches the native OS-level fullscreen 5-second Hard Lock countdown overlay.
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
