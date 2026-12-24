/// Stub fallback for platforms without direct file download.
String detectPlatformAssetHint() => 'generic';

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

Future<DownloadVerifyResult> verifyDownloadedApk(
  String filePath, {
  int expectedBytes = 0,
}) async =>
    const DownloadVerifyResult(ok: false, error: 'Unsupported on Web.');

Future<String?> downloadUpdateFile({
  required String url,
  required String filename,
  void Function(double progress)? onProgress,
}) async =>
    null;

Future<bool> launchDownloadedInstaller(String filePath) async => false;
