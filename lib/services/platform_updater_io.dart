import 'dart:io';
import 'package:http/http.dart' as http;
import 'device_bridge.dart';

/// Returns a platform + architecture hint used to pick the matching GitHub
/// Release asset (e.g. windows-arm64, windows-x64, linux-x64, macos, android, ios).
String detectPlatformAssetHint() {
  if (Platform.isWindows) {
    final arch = (Platform.environment['PROCESSOR_ARCHITECTURE'] ?? '')
        .toLowerCase();
    final wow = (Platform.environment['PROCESSOR_ARCHITEW6432'] ?? '')
        .toLowerCase();
    if (arch.contains('arm64') || wow.contains('arm64')) {
      return 'windows-arm64';
    }
    return 'windows-x64';
  }
  if (Platform.isLinux) return 'linux-x64';
  if (Platform.isMacOS) return 'macos';
  if (Platform.isAndroid) return 'android';
  if (Platform.isIOS) return 'ios';
  return 'generic';
}

Future<Directory> _resolveDownloadDirectory() async {
  if (Platform.isAndroid) {
    // Must match android/app/src/main/res/xml/file_paths.xml (<cache-path name="apk_updates" path="updates/" />)
    final cacheBase = await DeviceBridge.getAppCacheDir();
    final updatesDir = Directory('$cacheBase${Platform.pathSeparator}updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }
    return updatesDir;
  }
  final home = Platform.environment['USERPROFILE'] ??
      Platform.environment['HOME'] ??
      '';
  if (home.isNotEmpty) {
    final downloads = Directory('$home${Platform.pathSeparator}Downloads');
    if (await downloads.exists()) {
      return downloads;
    }
  }
  return Directory.systemTemp;
}

class DownloadVerifyResult {
  final bool ok;
  final String? filePath;
  final int byteLength;
  final String error;

  const DownloadVerifyResult({
    required this.ok,
    this.filePath,
    this.byteLength = 0,
    this.error = '',
  });
}

/// Validates a downloaded Android APK before launching the system installer:
/// confirms non-empty size (>= 1 MB), expected byte size match (when known),
/// and valid ZIP/APK magic header (`PK\x03\x04`).
Future<DownloadVerifyResult> verifyDownloadedApk(
  String filePath, {
  int expectedBytes = 0,
}) async {
  try {
    final file = File(filePath);
    if (!await file.exists()) {
      return const DownloadVerifyResult(
        ok: false,
        error: 'Downloaded APK file was not found on disk.',
      );
    }
    final size = await file.length();
    if (size < 1024 * 1024) {
      return DownloadVerifyResult(
        ok: false,
        byteLength: size,
        error: 'Downloaded APK is too small ($size bytes) — download may be corrupted.',
      );
    }
    if (expectedBytes > 0 && size != expectedBytes) {
      return DownloadVerifyResult(
        ok: false,
        byteLength: size,
        error:
            'APK integrity check failed: expected $expectedBytes bytes but got $size bytes.',
      );
    }
    final raf = await file.open();
    try {
      final header = await raf.read(4);
      if (header.length < 4 || header[0] != 0x50 || header[1] != 0x4B) {
        return DownloadVerifyResult(
          ok: false,
          byteLength: size,
          error: 'Downloaded file is not a valid Android APK package (invalid ZIP header).',
        );
      }
    } finally {
      await raf.close();
    }
    return DownloadVerifyResult(ok: true, filePath: filePath, byteLength: size);
  } catch (e) {
    return DownloadVerifyResult(
      ok: false,
      error: 'Failed to verify downloaded APK: $e',
    );
  }
}

/// Downloads a GitHub Release installer/package and streams progress updates
/// to [onProgress]. On Android, saves into `<cacheDir>/updates/` so Android's
/// `FileProvider` can expose a valid `content://` URI safely.
Future<String?> downloadUpdateFile({
  required String url,
  required String filename,
  void Function(double progress)? onProgress,
}) async {
  final client = http.Client();
  try {
    final req = http.Request('GET', Uri.parse(url));
    req.headers['Accept'] = 'application/octet-stream';
    final resp = await client.send(req).timeout(const Duration(minutes: 5));
    if (resp.statusCode != 200) return null;

    final dir = await _resolveDownloadDirectory();
    final safeName = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final partFile = File('${dir.path}${Platform.pathSeparator}$safeName.part');
    final finalFile = File('${dir.path}${Platform.pathSeparator}$safeName');
    final sink = partFile.openWrite();

    final total = resp.contentLength ?? 0;
    int received = 0;
    await for (final chunk in resp.stream) {
      sink.add(chunk);
      received += chunk.length;
      if (total > 0 && onProgress != null) {
        onProgress((received / total).clamp(0.0, 1.0));
      }
    }
    await sink.flush();
    await sink.close();
    if (await finalFile.exists()) {
      await finalFile.delete();
    }
    await partFile.rename(finalFile.path);
    onProgress?.call(1.0);
    return finalFile.path;
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// Launches a downloaded installer:
/// - Android: uses native `FileProvider` `content://` URI + `FLAG_GRANT_READ_URI_PERMISSION`.
/// - Windows: launches `.exe` / `.msix`.
/// - Linux/macOS: opens containing directory.
Future<bool> launchDownloadedInstaller(String filePath) async {
  try {
    if (Platform.isAndroid) {
      final res = await DeviceBridge.installApk(filePath);
      return res.ok;
    }
    if (Platform.isWindows) {
      await Process.start(
        'cmd',
        ['/c', 'start', '', filePath],
        mode: ProcessStartMode.detached,
      );
      return true;
    }
    if (Platform.isLinux) {
      final dir = File(filePath).parent.path;
      await Process.start('xdg-open', [dir], mode: ProcessStartMode.detached);
      return true;
    }
    if (Platform.isMacOS) {
      await Process.start('open', ['-R', filePath], mode: ProcessStartMode.detached);
      return true;
    }
    return false;
  } catch (_) {
    return false;
  }
}
