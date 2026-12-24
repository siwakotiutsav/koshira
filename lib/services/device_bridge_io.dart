import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

typedef _WinPlaySoundCNative = Int32 Function(
  Pointer<Utf16> pszSound,
  IntPtr hmod,
  Uint32 fdwSound,
);
typedef _WinPlaySoundCDart = int Function(
  Pointer<Utf16> pszSound,
  int hmod,
  int fdwSound,
);

const int _sndSync = 0x0000;
const int _sndNodefault = 0x0002;
const int _sndFilename = 0x00020000;

bool _playWindowsWavSync(String path) {
  try {
    final winmm = DynamicLibrary.open('winmm.dll');
    final playSound = winmm.lookupFunction<_WinPlaySoundCNative, _WinPlaySoundCDart>(
      'PlaySoundW',
    );
    final ptr = path.toNativeUtf16();
    try {
      return playSound(ptr, 0, _sndFilename | _sndSync | _sndNodefault) != 0;
    } finally {
      calloc.free(ptr);
    }
  } catch (_) {
    return false;
  }
}

void _stopWindowsWav() {
  try {
    final winmm = DynamicLibrary.open('winmm.dll');
    final playSound = winmm.lookupFunction<_WinPlaySoundCNative, _WinPlaySoundCDart>(
      'PlaySoundW',
    );
    playSound(nullptr, 0, 0);
  } catch (_) {}
}

class DeviceAppEntry {
  final String name;
  final String identifier;
  final String category;

  const DeviceAppEntry({
    required this.name,
    required this.identifier,
    this.category = 'Installed',
  });
}

class DeviceHardwareInfo {
  final String platform;
  final String manufacturer;
  final String model;
  final String hardware;
  final String socManufacturer;
  final String socModel;
  final List<String> abis;

  const DeviceHardwareInfo({
    required this.platform,
    this.manufacturer = '',
    this.model = '',
    this.hardware = '',
    this.socManufacturer = '',
    this.socModel = '',
    this.abis = const [],
  });

  String get combinedDescriptor =>
      '$manufacturer $model $hardware $socManufacturer $socModel'.toLowerCase();
}

class ApkInstallResult {
  final bool ok;
  final bool needsPermission;
  final String error;

  const ApkInstallResult({
    required this.ok,
    this.needsPermission = false,
    this.error = '',
  });
}

class DeviceBridge {
  static const MethodChannel _channel = MethodChannel('com.koshira.app/device');
  static Process? _activeUnixAudioProc;
  static void Function(String utterance)? _onWakeWordUtterance;

  static void setOnWakeWordUtterance(void Function(String utterance)? cb) {
    _onWakeWordUtterance = cb;
    if (cb == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWakeWordUtterance' && call.arguments is String) {
        _onWakeWordUtterance?.call(call.arguments as String);
      }
    });
  }

  static const List<DeviceAppEntry> fallbackApps = [
    DeviceAppEntry(name: 'YouTube', identifier: 'youtube', category: 'Video'),
    DeviceAppEntry(name: 'Instagram', identifier: 'instagram', category: 'Social'),
    DeviceAppEntry(name: 'TikTok', identifier: 'tiktok', category: 'Social'),
    DeviceAppEntry(name: 'Discord', identifier: 'discord', category: 'Chat'),
    DeviceAppEntry(name: 'Reddit', identifier: 'reddit', category: 'Social'),
    DeviceAppEntry(name: 'X / Twitter', identifier: 'twitter', category: 'Social'),
    DeviceAppEntry(name: 'Twitch', identifier: 'twitch', category: 'Video'),
    DeviceAppEntry(name: 'Netflix', identifier: 'netflix', category: 'Video'),
    DeviceAppEntry(name: 'Steam', identifier: 'steam', category: 'Games'),
    DeviceAppEntry(name: 'Spotify', identifier: 'spotify', category: 'Media'),
    DeviceAppEntry(name: 'Chrome', identifier: 'chrome', category: 'Browser'),
    DeviceAppEntry(name: 'Microsoft Edge', identifier: 'msedge', category: 'Browser'),
    DeviceAppEntry(name: 'WhatsApp', identifier: 'whatsapp', category: 'Chat'),
    DeviceAppEntry(name: 'Telegram', identifier: 'telegram', category: 'Chat'),
  ];

  /// Requests Microphone, Speech Recognition & Notification permissions on-demand
  /// when the user explicitly activates Voice Mode or Push-to-Talk.
  static Future<bool> requestVoicePermissions() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final granted =
            await _channel.invokeMethod<bool>('requestVoicePermissions');
        return granted ?? false;
      } catch (_) {
        return false;
      }
    }
    return true;
  }

  static Future<bool> hasMicrophonePermission() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final granted =
            await _channel.invokeMethod<bool>('hasMicrophonePermission');
        return granted ?? false;
      } catch (_) {
        return false;
      }
    }
    return true;
  }

  /// Captures a single spoken utterance using the platform's built-in speech
  /// recognizer (Android SpeechRecognizer Intent or Windows System.Speech).
  static Future<String?> listenOnce({
    String prompt = 'Listening for Koshira...',
    int timeoutSeconds = 6,
  }) async {
    if (Platform.isAndroid) {
      try {
        final text = await _channel.invokeMethod<String>(
          'startSpeechCapture',
          {'prompt': prompt},
        );
        final clean = text?.trim() ?? '';
        return clean.isEmpty ? null : clean;
      } catch (_) {
        return null;
      }
    }

    if (Platform.isWindows) {
      try {
        final script = '''
try {
  Add-Type -AssemblyName System.Speech
  \$rec = New-Object System.Speech.Recognition.SpeechRecognitionEngine
  \$rec.SetInputToDefaultAudioDevice()
  \$rec.LoadGrammar((New-Object System.Speech.Recognition.DictationGrammar))
  \$res = \$rec.Recognize([TimeSpan]::FromSeconds($timeoutSeconds))
  \$rec.Dispose()
  if (\$res -ne \$null -and \$res.Text) { Write-Output \$res.Text }
} catch { }
''';
        final result = await Process.run(
          'powershell.exe',
          ['-NoProfile', '-NonInteractive', '-Command', script],
        ).timeout(Duration(seconds: timeoutSeconds + 4));
        if (result.exitCode == 0) {
          final out = (result.stdout as String).trim();
          if (out.isNotEmpty) return out;
        }
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  /// Discovers real installed applications available on the user's device for
  /// Detox Mode app blocking selection.
  static Future<List<DeviceAppEntry>> getInstalledDeviceApps() async {
    final discovered = <String, DeviceAppEntry>{};

    if (Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMethod<List<dynamic>>('getInstalledApps');
        if (raw != null) {
          for (final item in raw.whereType<Map>()) {
            final name = (item['name'] ?? '').toString().trim();
            final pkg = (item['package'] ?? name).toString().trim();
            if (name.isNotEmpty) {
              discovered[name.toLowerCase()] = DeviceAppEntry(
                name: name,
                identifier: pkg,
                category: 'Device App',
              );
            }
          }
        }
      } catch (_) {}
    } else if (Platform.isWindows) {
      final roots = <String>[
        r'C:\ProgramData\Microsoft\Windows\Start Menu\Programs',
        if (Platform.environment['APPDATA'] != null)
          '${Platform.environment['APPDATA']}\\Microsoft\\Windows\\Start Menu\\Programs',
      ];
      for (final root in roots) {
        final dir = Directory(root);
        if (!dir.existsSync()) continue;
        try {
          await for (final entity in dir.list(recursive: true, followLinks: false)) {
            if (entity is File && entity.path.toLowerCase().endsWith('.lnk')) {
              final base = entity.uri.pathSegments.last;
              final name = base.substring(0, base.length - 4).trim();
              final lower = name.toLowerCase();
              if (name.isEmpty ||
                  lower.contains('uninstall') ||
                  lower.contains('readme') ||
                  lower.contains('help') ||
                  lower.contains('koshira')) {
                continue;
              }
              discovered[lower] = DeviceAppEntry(
                name: name,
                identifier: lower.replaceAll(' ', ''),
                category: 'Installed on PC',
              );
            }
          }
        } catch (_) {}
      }
    } else if (Platform.isMacOS) {
      final roots = <String>[
        '/Applications',
        if (Platform.environment['HOME'] != null)
          '${Platform.environment['HOME']}/Applications',
      ];
      for (final root in roots) {
        final dir = Directory(root);
        if (!dir.existsSync()) continue;
        try {
          await for (final entity in dir.list(followLinks: false)) {
            if (entity.path.endsWith('.app')) {
              final seg = entity.uri.pathSegments
                  .where((s) => s.isNotEmpty)
                  .last;
              final name = seg.replaceAll('.app', '').trim();
              if (name.isNotEmpty && name.toLowerCase() != 'koshira') {
                discovered[name.toLowerCase()] = DeviceAppEntry(
                  name: name,
                  identifier: name.toLowerCase(),
                  category: 'Mac App',
                );
              }
            }
          }
        } catch (_) {}
      }
    } else if (Platform.isLinux) {
      final roots = <String>[
        '/usr/share/applications',
        if (Platform.environment['HOME'] != null)
          '${Platform.environment['HOME']}/.local/share/applications',
      ];
      for (final root in roots) {
        final dir = Directory(root);
        if (!dir.existsSync()) continue;
        try {
          await for (final entity in dir.list(followLinks: false)) {
            if (entity is File && entity.path.endsWith('.desktop')) {
              final lines = await entity.readAsLines();
              for (final line in lines) {
                if (line.startsWith('Name=')) {
                  final name = line.substring(5).trim();
                  if (name.isNotEmpty && name.toLowerCase() != 'koshira') {
                    discovered[name.toLowerCase()] = DeviceAppEntry(
                      name: name,
                      identifier: name.toLowerCase(),
                      category: 'Linux App',
                    );
                  }
                  break;
                }
              }
            }
          }
        } catch (_) {}
      }
    }

    if (discovered.isEmpty) {
      return fallbackApps;
    }

    final list = discovered.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  /// Checks whether any user-blocked desktop application is currently running
  /// during an active Detox session so Koshira can surface the Detox Overlay.
  static Future<String?> detectRunningBlockedApp(
    List<String> blockedApps,
  ) async {
    if (blockedApps.isEmpty) return null;
    try {
      String output = '';
      if (Platform.isWindows) {
        final r = await Process.run('tasklist', ['/FO', 'CSV', '/NH'])
            .timeout(const Duration(seconds: 3));
        if (r.exitCode == 0) output = (r.stdout as String).toLowerCase();
      } else if (Platform.isMacOS || Platform.isLinux) {
        final r = await Process.run('ps', ['-eo', 'comm'])
            .timeout(const Duration(seconds: 3));
        if (r.exitCode == 0) output = (r.stdout as String).toLowerCase();
      } else {
        return null;
      }

      if (output.isEmpty) return null;
      for (final app in blockedApps) {
        final token = app
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '')
            .trim();
        if (token.length < 3) continue;
        if (output.contains(token)) {
          return app;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Returns a writable per-app cache directory across Android, iOS, Windows,
  /// macOS, and Linux (safe on Android 14–16 scoped storage / Pixel 10 Pro).
  static Future<String> getAppCacheDir() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final dir = await _channel.invokeMethod<String>('getAppCacheDir');
        if (dir != null && dir.isNotEmpty) return dir;
      } catch (_) {}
      return Directory.systemTemp.path;
    }
    if (Platform.isWindows) {
      final base =
          Platform.environment['LOCALAPPDATA'] ?? Directory.systemTemp.path;
      return '$base\\Koshira';
    }
    if (Platform.isMacOS) {
      final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
      return '$home/Library/Caches/Koshira';
    }
    if (Platform.isLinux) {
      final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
      return '$home/.cache/koshira';
    }
    return Directory.systemTemp.path;
  }

  /// Plays a local PCM WAV file natively with low latency across every platform:
  /// - Android: `android.media.MediaPlayer` (`USAGE_ASSISTANT` / `SPEECH`)
  /// - iOS: `AVAudioPlayer` (`AVAudioSession .playback / .spokenAudio`)
  /// - Windows (x64 & ARM64): Win32 `PlaySoundW` (`winmm.dll` via FFI)
  /// - macOS: `afplay`
  /// - Linux: `paplay` (PulseAudio / PipeWire) with fallback to `aplay`
  static Future<bool> playWavFile(String wavPath) async {
    await stopWavFile();
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final ok = await _channel.invokeMethod<bool>(
          'playWavFile',
          {'path': wavPath},
        );
        return ok ?? false;
      }
      if (Platform.isWindows) {
        return await Isolate.run(() => _playWindowsWavSync(wavPath));
      }
      if (Platform.isMacOS) {
        _activeUnixAudioProc = await Process.start('afplay', [wavPath]);
        final code = await _activeUnixAudioProc!.exitCode;
        _activeUnixAudioProc = null;
        return code == 0;
      }
      if (Platform.isLinux) {
        try {
          _activeUnixAudioProc = await Process.start('paplay', [wavPath]);
          final code = await _activeUnixAudioProc!.exitCode;
          _activeUnixAudioProc = null;
          if (code == 0) return true;
        } catch (_) {}
        _activeUnixAudioProc = await Process.start('aplay', [wavPath]);
        final code = await _activeUnixAudioProc!.exitCode;
        _activeUnixAudioProc = null;
        return code == 0;
      }
    } catch (_) {
      _activeUnixAudioProc = null;
    }
    return false;
  }

  static Future<void> stopWavFile() async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        await _channel.invokeMethod<void>('stopWavFile');
      } else if (Platform.isWindows) {
        _stopWindowsWav();
      } else {
        _activeUnixAudioProc?.kill();
        _activeUnixAudioProc = null;
      }
    } catch (_) {
      _activeUnixAudioProc = null;
    }
  }

  /// Queries SoC / architecture metadata for NPU-first Kokoro provider selection
  /// and ABI-matched Android APK updates.
  static Future<DeviceHardwareInfo> getDeviceHardwareInfo() async {
    if (Platform.isAndroid) {
      try {
        final raw = await _channel
            .invokeMethod<Map<dynamic, dynamic>>('getDeviceHardwareInfo');
        if (raw != null) {
          return DeviceHardwareInfo(
            platform: 'android',
            manufacturer: (raw['manufacturer'] ?? '').toString(),
            model: (raw['model'] ?? '').toString(),
            hardware: (raw['hardware'] ?? '').toString(),
            socManufacturer: (raw['socManufacturer'] ?? '').toString(),
            socModel: (raw['socModel'] ?? '').toString(),
            abis: (raw['abis'] as List?)?.map((e) => e.toString()).toList() ??
                const [],
          );
        }
      } catch (_) {}
      return const DeviceHardwareInfo(platform: 'android');
    }
    if (Platform.isWindows) {
      final arch = Platform.environment['PROCESSOR_ARCHITECTURE'] ?? '';
      final id = Platform.environment['PROCESSOR_IDENTIFIER'] ?? '';
      return DeviceHardwareInfo(
        platform: 'windows',
        hardware: arch,
        socModel: id,
        abis: [arch],
      );
    }
    if (Platform.isIOS) return const DeviceHardwareInfo(platform: 'ios');
    if (Platform.isMacOS) return const DeviceHardwareInfo(platform: 'macos');
    if (Platform.isLinux) return const DeviceHardwareInfo(platform: 'linux');
    return const DeviceHardwareInfo(platform: 'unknown');
  }

  static Future<bool> isDeviceSilentOrDnd() async {
    if (Platform.isAndroid) {
      try {
        return await _channel.invokeMethod<bool>('isDeviceSilentOrDnd') ?? false;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  static Future<bool> isIgnoringBatteryOptimizations() async {
    if (Platform.isAndroid) {
      try {
        return await _channel
                .invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
            true;
      } catch (_) {
        return true;
      }
    }
    return true;
  }

  static Future<bool> requestIgnoreBatteryOptimizations() async {
    if (Platform.isAndroid) {
      try {
        return await _channel
                .invokeMethod<bool>('requestIgnoreBatteryOptimizations') ??
            false;
      } catch (_) {
        return false;
      }
    }
    return true;
  }

  static Future<bool> canRequestPackageInstalls() async {
    if (Platform.isAndroid) {
      try {
        return await _channel.invokeMethod<bool>('canRequestPackageInstalls') ??
            false;
      } catch (_) {
        return false;
      }
    }
    return true;
  }

  static Future<bool> requestInstallPackagesPermission() async {
    if (Platform.isAndroid) {
      try {
        return await _channel
                .invokeMethod<bool>('requestInstallPackagesPermission') ??
            false;
      } catch (_) {
        return false;
      }
    }
    return true;
  }

  static Future<List<String>> getDeviceAbis() async {
    if (Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMethod<List<dynamic>>('getDeviceAbis');
        if (raw != null) return raw.map((e) => e.toString()).toList();
      } catch (_) {}
    }
    return const [];
  }

  static Future<ApkInstallResult> installApk(String apkPath) async {
    if (!Platform.isAndroid) {
      return const ApkInstallResult(
        ok: false,
        error: 'APK installation is only supported on Android.',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'installApk',
        {'path': apkPath},
      );
      if (res == null) {
        return const ApkInstallResult(
          ok: false,
          error: 'No response from Android package installer bridge.',
        );
      }
      return ApkInstallResult(
        ok: res['ok'] == true,
        needsPermission: res['needsPermission'] == true,
        error: (res['error'] ?? '').toString(),
      );
    } catch (e) {
      return ApkInstallResult(
        ok: false,
        error: 'APK installer channel error: $e',
      );
    }
  }

  static Future<bool> startWakeWordService(String wakePhrase) async {
    if (Platform.isAndroid) {
      try {
        return await _channel.invokeMethod<bool>(
              'startWakeWordService',
              {'wakePhrase': wakePhrase},
            ) ??
            false;
      } catch (_) {
        return false;
      }
    }
    return true;
  }

  static Future<void> stopWakeWordService() async {
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<bool>('stopWakeWordService');
      } catch (_) {}
    }
  }
}
