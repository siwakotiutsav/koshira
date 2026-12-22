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

class DeviceBridge {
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
}
