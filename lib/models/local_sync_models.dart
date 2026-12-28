class PairedSyncDevice {
  final String deviceId;
  final String deviceName;
  final String fingerprint;
  final String lastHost;
  final int lastPort;
  final DateTime pairedAt;
  final DateTime? lastSyncedAt;

  const PairedSyncDevice({
    required this.deviceId,
    required this.deviceName,
    required this.fingerprint,
    this.lastHost = '',
    this.lastPort = 0,
    required this.pairedAt,
    this.lastSyncedAt,
  });

  PairedSyncDevice copyWith({
    String? deviceName,
    String? fingerprint,
    String? lastHost,
    int? lastPort,
    DateTime? lastSyncedAt,
  }) =>
      PairedSyncDevice(
        deviceId: deviceId,
        deviceName: deviceName ?? this.deviceName,
        fingerprint: fingerprint ?? this.fingerprint,
        lastHost: lastHost ?? this.lastHost,
        lastPort: lastPort ?? this.lastPort,
        pairedAt: pairedAt,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      );

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'deviceName': deviceName,
        'fingerprint': fingerprint,
        'lastHost': lastHost,
        'lastPort': lastPort,
        'pairedAt': pairedAt.toIso8601String(),
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
      };

  factory PairedSyncDevice.fromJson(Map<String, dynamic> json) =>
      PairedSyncDevice(
        deviceId: json['deviceId'] as String? ?? '',
        deviceName: json['deviceName'] as String? ?? 'Koshira Device',
        fingerprint: json['fingerprint'] as String? ?? '',
        lastHost: json['lastHost'] as String? ?? '',
        lastPort: json['lastPort'] as int? ?? 0,
        pairedAt: DateTime.tryParse(json['pairedAt'] as String? ?? '') ??
            DateTime.now(),
        lastSyncedAt: json['lastSyncedAt'] != null
            ? DateTime.tryParse(json['lastSyncedAt'] as String)
            : null,
      );
}

class DiscoveredLanPeer {
  final String deviceId;
  final String deviceName;
  final String fingerprint;
  final String host;
  final int port;
  final DateTime discoveredAt;
  final bool isPaired;

  const DiscoveredLanPeer({
    required this.deviceId,
    required this.deviceName,
    required this.fingerprint,
    required this.host,
    required this.port,
    required this.discoveredAt,
    this.isPaired = false,
  });

  DiscoveredLanPeer copyWith({
    String? deviceName,
    String? fingerprint,
    String? host,
    int? port,
    DateTime? discoveredAt,
    bool? isPaired,
  }) =>
      DiscoveredLanPeer(
        deviceId: deviceId,
        deviceName: deviceName ?? this.deviceName,
        fingerprint: fingerprint ?? this.fingerprint,
        host: host ?? this.host,
        port: port ?? this.port,
        discoveredAt: discoveredAt ?? this.discoveredAt,
        isPaired: isPaired ?? this.isPaired,
      );
}

class LanSyncConfig {
  final bool enabled;
  final bool autoSyncOnLan;
  final String deviceId;
  final String deviceName;
  final String deviceFingerprint;
  final List<PairedSyncDevice> pairedDevices;
  final DateTime? lastSyncedAt;
  final String lastStatus;

  const LanSyncConfig({
    this.enabled = true,
    this.autoSyncOnLan = true,
    this.deviceId = '',
    this.deviceName = 'My Koshira Device',
    this.deviceFingerprint = '',
    this.pairedDevices = const [],
    this.lastSyncedAt,
    this.lastStatus = 'Ready · Pair a device on the same Wi-Fi',
  });

  LanSyncConfig copyWith({
    bool? enabled,
    bool? autoSyncOnLan,
    String? deviceId,
    String? deviceName,
    String? deviceFingerprint,
    List<PairedSyncDevice>? pairedDevices,
    DateTime? lastSyncedAt,
    String? lastStatus,
  }) =>
      LanSyncConfig(
        enabled: enabled ?? this.enabled,
        autoSyncOnLan: autoSyncOnLan ?? this.autoSyncOnLan,
        deviceId: deviceId ?? this.deviceId,
        deviceName: deviceName ?? this.deviceName,
        deviceFingerprint: deviceFingerprint ?? this.deviceFingerprint,
        pairedDevices: pairedDevices ?? this.pairedDevices,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        lastStatus: lastStatus ?? this.lastStatus,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'autoSyncOnLan': autoSyncOnLan,
        'deviceId': deviceId,
        'deviceName': deviceName,
        'deviceFingerprint': deviceFingerprint,
        'pairedDevices': pairedDevices.map((d) => d.toJson()).toList(),
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
        'lastStatus': lastStatus,
      };

  factory LanSyncConfig.fromJson(Map<String, dynamic> json) => LanSyncConfig(
        enabled: json['enabled'] as bool? ?? true,
        autoSyncOnLan: json['autoSyncOnLan'] as bool? ?? true,
        deviceId: json['deviceId'] as String? ?? '',
        deviceName: json['deviceName'] as String? ?? 'My Koshira Device',
        deviceFingerprint: json['deviceFingerprint'] as String? ?? '',
        pairedDevices: (json['pairedDevices'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(PairedSyncDevice.fromJson)
            .toList(),
        lastSyncedAt: json['lastSyncedAt'] != null
            ? DateTime.tryParse(json['lastSyncedAt'] as String)
            : null,
        lastStatus: json['lastStatus'] as String? ??
            'Ready · Pair a device on the same Wi-Fi',
      );
}

class FileSyncConfig {
  final bool enabled;
  final String filePath;
  final DateTime? lastSyncedAt;
  final String lastStatus;
  final String lastSyncedHash;

  const FileSyncConfig({
    this.enabled = false,
    this.filePath = '',
    this.lastSyncedAt,
    this.lastStatus = 'Not linked · Choose a OneDrive or shared folder file',
    this.lastSyncedHash = '',
  });

  bool get isConfigured => enabled && filePath.trim().isNotEmpty;

  FileSyncConfig copyWith({
    bool? enabled,
    String? filePath,
    DateTime? lastSyncedAt,
    String? lastStatus,
    String? lastSyncedHash,
  }) =>
      FileSyncConfig(
        enabled: enabled ?? this.enabled,
        filePath: filePath ?? this.filePath,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        lastStatus: lastStatus ?? this.lastStatus,
        lastSyncedHash: lastSyncedHash ?? this.lastSyncedHash,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'filePath': filePath,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
        'lastStatus': lastStatus,
        'lastSyncedHash': lastSyncedHash,
      };

  factory FileSyncConfig.fromJson(Map<String, dynamic> json) => FileSyncConfig(
        enabled: json['enabled'] as bool? ?? false,
        filePath: json['filePath'] as String? ?? '',
        lastSyncedAt: json['lastSyncedAt'] != null
            ? DateTime.tryParse(json['lastSyncedAt'] as String)
            : null,
        lastStatus: json['lastStatus'] as String? ??
            'Not linked · Choose a OneDrive or shared folder file',
        lastSyncedHash: json['lastSyncedHash'] as String? ?? '',
      );
}

class SyncOnboardingPrefs {
  final bool dismissed;
  final DateTime? dismissedAt;

  const SyncOnboardingPrefs({
    this.dismissed = false,
    this.dismissedAt,
  });

  SyncOnboardingPrefs copyWith({
    bool? dismissed,
    DateTime? dismissedAt,
  }) =>
      SyncOnboardingPrefs(
        dismissed: dismissed ?? this.dismissed,
        dismissedAt: dismissedAt ?? this.dismissedAt,
      );

  Map<String, dynamic> toJson() => {
        'dismissed': dismissed,
        'dismissedAt': dismissedAt?.toIso8601String(),
      };

  factory SyncOnboardingPrefs.fromJson(Map<String, dynamic> json) =>
      SyncOnboardingPrefs(
        dismissed: json['dismissed'] as bool? ?? false,
        dismissedAt: json['dismissedAt'] != null
            ? DateTime.tryParse(json['dismissedAt'] as String)
            : null,
      );
}
