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
  static void setOnWakeWordUtterance(void Function(String utterance)? cb) {}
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

  static Future<bool> requestVoicePermissions() async => false;

  static Future<bool> hasMicrophonePermission() async => false;

  static Future<String?> listenOnce({String prompt = 'Listening for Koshira...'}) async =>
      null;

  static Future<List<DeviceAppEntry>> getInstalledDeviceApps() async =>
      fallbackApps;

  static Future<String?> detectRunningBlockedApp(
    List<String> blockedApps,
  ) async =>
      null;

  static Future<String> getAppCacheDir() async => '';

  static Future<bool> playWavFile(String wavPath) async => false;

  static Future<void> stopWavFile() async {}

  static Future<DeviceHardwareInfo> getDeviceHardwareInfo() async =>
      const DeviceHardwareInfo(platform: 'web');

  static Future<bool> isDeviceSilentOrDnd() async => false;

  static Future<bool> isIgnoringBatteryOptimizations() async => true;

  static Future<bool> requestIgnoreBatteryOptimizations() async => true;

  static Future<bool> canRequestPackageInstalls() async => false;

  static Future<bool> requestInstallPackagesPermission() async => false;

  static Future<List<String>> getDeviceAbis() async => const [];

  static Future<ApkInstallResult> installApk(String apkPath) async =>
      const ApkInstallResult(ok: false, error: 'Unsupported on Web.');

  static Future<bool> startWakeWordService(String wakePhrase) async => false;

  static Future<void> stopWakeWordService() async {}
}
