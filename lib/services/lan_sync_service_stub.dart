import 'dart:typed_data';
import '../models/local_sync_models.dart';
import 'secure_key_storage.dart';

typedef LanSnapshotProvider = Map<String, dynamic> Function();
typedef LanSnapshotApplier = Future<void> Function(
  Map<String, dynamic> mergedSnapshot,
);
typedef LanPeerPairedCallback = Future<void> Function(
  PairedSyncDevice peer,
  String sharedSecretHex,
);

/// Web/non-IO stub for Same-Wi-Fi Auto-Sync.
class LanSyncService {
  final SecureKeyStorage secureStorage;

  LanSyncService({required this.secureStorage});

  bool get isRunning => false;
  int get listeningPort => 0;
  String get localIpAddress => '127.0.0.1';
  String? get activePairingPin => null;
  DateTime? get pairingPinExpiresAt => null;
  List<DiscoveredLanPeer> get discoveredPeers => const [];

  static Uint8List buildMdnsAnnouncementPacket({
    required String deviceId,
    required String deviceName,
    required String fingerprint,
    required int port,
  }) =>
      Uint8List(0);

  static DiscoveredLanPeer? parseMdnsAnnouncementPacket(
    Uint8List data,
    String sourceIp,
  ) =>
      null;

  Future<void> start({
    required LanSyncConfig config,
    required LanSnapshotProvider getSnapshot,
    required LanSnapshotApplier applyMergedSnapshot,
    required LanPeerPairedCallback onPeerPaired,
    void Function()? onPeersChanged,
    void Function(String status)? onStatusChanged,
    bool loopbackOnly = false,
    int preferredPort = 0,
    bool enableMdns = true,
  }) async {}

  void updateConfig(LanSyncConfig config) {}

  String startPairingSession({Duration ttl = const Duration(minutes: 5)}) =>
      '000000';

  void cancelPairingSession() {}

  String? buildActiveQrPayload() => null;

  Future<void> triggerMdnsDiscovery() async {}

  Future<({bool ok, String message, PairedSyncDevice? peer, String? secretHex})>
      pairWithPeer({
    required String host,
    required int port,
    required String pin,
  }) async =>
          (
            ok: false,
            message: 'Same-Wi-Fi LAN sync requires Android, iOS, Windows, macOS, or Linux.',
            peer: null,
            secretHex: null,
          );

  Future<({bool ok, String message})> syncWithPairedPeer(
    PairedSyncDevice peer,
  ) async =>
      (ok: false, message: 'LAN sync unavailable on this platform.');

  Future<int> syncAllReachablePairedPeers() async => 0;

  Future<void> stop() async {}
}
