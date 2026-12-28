import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/local_sync_models.dart';
import 'local_sync_crypto.dart';
import 'local_sync_merger.dart';
import 'secure_key_storage.dart';

typedef LanSnapshotProvider = Map<String, dynamic> Function();
typedef LanSnapshotApplier = Future<void> Function(
  Map<String, dynamic> mergedSnapshot,
);
typedef LanPeerPairedCallback = Future<void> Function(
  PairedSyncDevice peer,
  String sharedSecretHex,
);

/// Privacy-First Same-Wi-Fi Auto-Sync Engine:
/// - Pure-Dart RFC 6762 mDNS multicast (`224.0.0.251:5353`) discovery & announcement
///   for `_koshira-sync._tcp.local` (works across Windows ARM64/x64, Android,
///   iOS, macOS, and Linux with zero native plugin build risk).
/// - Local HTTP server exposing `/koshira/info`, `/koshira/pair` (6-digit PIN / QR),
///   and `/koshira/sync` (authenticated-encrypted payload exchange).
/// - Automatically rejects unpaired devices (HTTP 401) and tampered/invalid MACs (HTTP 403).
/// - Stores all peer shared secrets strictly in OS secure storage (`SecureKeyStorage`).
class LanSyncService {
  static const String serviceType = '_koshira-sync._tcp.local';
  static final InternetAddress mdnsGroup = InternetAddress('224.0.0.251');
  static const int mdnsPort = 5353;

  final SecureKeyStorage secureStorage;

  LanSyncConfig _config = const LanSyncConfig();
  LanSnapshotProvider? _getSnapshot;
  LanSnapshotApplier? _applyMergedSnapshot;
  LanPeerPairedCallback? _onPeerPaired;
  void Function()? _onPeersChanged;
  void Function(String status)? _onStatusChanged;

  HttpServer? _httpServer;
  RawDatagramSocket? _mdnsSocket;
  Timer? _announceTimer;
  String _localIp = '127.0.0.1';
  int _listeningPort = 0;

  String? _activePairingPin;
  DateTime? _pairingPinExpiresAt;
  final Map<String, DiscoveredLanPeer> _discoveredPeers = {};
  final Set<String> _syncingPeerIds = {};

  LanSyncService({required this.secureStorage});

  bool get isRunning => _httpServer != null;
  int get listeningPort => _listeningPort;
  String get localIpAddress => _localIp;
  String? get activePairingPin {
    if (_activePairingPin == null || _pairingPinExpiresAt == null) return null;
    if (DateTime.now().isAfter(_pairingPinExpiresAt!)) {
      _activePairingPin = null;
      _pairingPinExpiresAt = null;
      return null;
    }
    return _activePairingPin;
  }

  DateTime? get pairingPinExpiresAt => _pairingPinExpiresAt;
  List<DiscoveredLanPeer> get discoveredPeers =>
      List.unmodifiable(_discoveredPeers.values);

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
  }) async {
    _config = config;
    _getSnapshot = getSnapshot;
    _applyMergedSnapshot = applyMergedSnapshot;
    _onPeerPaired = onPeerPaired;
    _onPeersChanged = onPeersChanged;
    _onStatusChanged = onStatusChanged;

    if (!config.enabled) {
      await stop();
      return;
    }

    if (_httpServer == null) {
      _localIp = loopbackOnly ? '127.0.0.1' : await _detectLanIpv4();
      _httpServer = await HttpServer.bind(
        loopbackOnly ? InternetAddress.loopbackIPv4 : InternetAddress.anyIPv4,
        preferredPort,
      );
      _listeningPort = _httpServer!.port;
      _httpServer!.listen(
        _handleHttpRequest,
        onError: (_) {},
      );
    }

    if (enableMdns && _mdnsSocket == null) {
      await _startMdns();
    }
  }

  void updateConfig(LanSyncConfig config) {
    _config = config;
    // Update paired flag on discovered peers
    final pairedIds = config.pairedDevices.map((d) => d.deviceId).toSet();
    for (final key in _discoveredPeers.keys.toList()) {
      final p = _discoveredPeers[key]!;
      _discoveredPeers[key] = p.copyWith(isPaired: pairedIds.contains(p.deviceId));
    }
    _onPeersChanged?.call();
  }

  /// Opens a time-limited pairing window with a fresh 6-digit PIN.
  String startPairingSession({Duration ttl = const Duration(minutes: 5)}) {
    final pin = LocalSyncCrypto.generatePairingPin();
    _activePairingPin = pin;
    _pairingPinExpiresAt = DateTime.now().add(ttl);
    return pin;
  }

  void cancelPairingSession() {
    _activePairingPin = null;
    _pairingPinExpiresAt = null;
  }

  /// Builds the QR pairing string for the currently active pairing session.
  String? buildActiveQrPayload() {
    final pin = activePairingPin;
    if (pin == null || _listeningPort <= 0) return null;
    return LocalSyncCrypto.buildPairingQrPayload(
      deviceId: _config.deviceId,
      deviceName: _config.deviceName,
      fingerprint: _config.deviceFingerprint,
      host: _localIp,
      port: _listeningPort,
      pin: pin,
    );
  }

  /// Broadcasts an mDNS query + local service announcement on the LAN.
  Future<void> triggerMdnsDiscovery() async {
    _sendMdnsQuery();
    _sendMdnsAnnouncement();
  }

  /// Initiates one-time pairing against a remote Koshira peer using its 6-digit PIN
  /// (entered manually or scanned via QR code).
  Future<({bool ok, String message, PairedSyncDevice? peer, String? secretHex})>
      pairWithPeer({
    required String host,
    required int port,
    required String pin,
  }) async {
    final cleanHost = host.trim();
    final cleanPin = pin.trim();
    if (cleanHost.isEmpty || port <= 0 || cleanPin.length != 6) {
      return (
        ok: false,
        message: 'Enter a valid peer address, port, and 6-digit PIN.',
        peer: null,
        secretHex: null,
      );
    }

    try {
      final uri = Uri.http('$cleanHost:$port', '/koshira/pair');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'pin': cleanPin,
              'deviceId': _config.deviceId,
              'deviceName': _config.deviceName,
              'fingerprint': _config.deviceFingerprint,
              'host': _localIp,
              'port': _listeningPort,
            }),
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) {
        final msg = _extractErrorMessage(response.body) ??
            'Pairing rejected (HTTP ${response.statusCode}). Check the 6-digit PIN.';
        return (ok: false, message: msg, peer: null, secretHex: null);
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final peerId = body['deviceId'] as String? ?? '';
      final peerName = body['deviceName'] as String? ?? 'Koshira Device';
      final peerFp = body['fingerprint'] as String? ?? '';
      final secretHex = body['sharedSecret'] as String? ?? '';
      if (peerId.isEmpty || secretHex.length != 64) {
        return (
          ok: false,
          message: 'Peer returned an invalid pairing handshake.',
          peer: null,
          secretHex: null,
        );
      }

      final paired = PairedSyncDevice(
        deviceId: peerId,
        deviceName: peerName,
        fingerprint: peerFp.isNotEmpty
            ? peerFp
            : LocalSyncCrypto.computeDeviceFingerprint(peerId),
        lastHost: cleanHost,
        lastPort: port,
        pairedAt: DateTime.now(),
      );
      await secureStorage.writeLanPeerSecret(peerId, secretHex);
      await _onPeerPaired?.call(paired, secretHex);
      return (
        ok: true,
        message: 'Paired securely with $peerName (${paired.fingerprint}).',
        peer: paired,
        secretHex: secretHex,
      );
    } catch (e) {
      return (
        ok: false,
        message: 'Could not reach peer at $cleanHost:$port ($e).',
        peer: null,
        secretHex: null,
      );
    }
  }

  /// Performs an authenticated-encrypted two-way snapshot merge with a paired peer.
  Future<({bool ok, String message})> syncWithPairedPeer(
    PairedSyncDevice peer,
  ) async {
    if (_syncingPeerIds.contains(peer.deviceId)) {
      return (ok: false, message: 'Already syncing with ${peer.deviceName}.');
    }
    final livePeer = _discoveredPeers[peer.deviceId];
    final host = (livePeer != null && livePeer.host.isNotEmpty)
        ? livePeer.host
        : peer.lastHost;
    final port = (livePeer != null && livePeer.port > 0)
        ? livePeer.port
        : peer.lastPort;
    if (host.isEmpty || port <= 0) {
      return (
        ok: false,
        message: '${peer.deviceName} is not currently discovered on this Wi-Fi.',
      );
    }

    final secret = await secureStorage.readLanPeerSecret(peer.deviceId);
    if (secret.length != 64) {
      return (
        ok: false,
        message: 'Missing secure pairing key for ${peer.deviceName}. Pair again.',
      );
    }

    _syncingPeerIds.add(peer.deviceId);
    try {
      final localSnap = _getSnapshot?.call() ?? <String, dynamic>{};
      final envelope = LocalSyncCrypto.encryptPayload(
        plaintextJson: jsonEncode(localSnap),
        sharedSecretHex: secret,
        senderDeviceId: _config.deviceId,
      );

      final uri = Uri.http('$host:$port', '/koshira/sync');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(envelope),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 401 || response.statusCode == 403) {
        return (
          ok: false,
          message:
              '${peer.deviceName} rejected sync (unpaired or invalid key). Re-pair devices.',
        );
      }
      if (response.statusCode != 200) {
        return (
          ok: false,
          message: 'Peer sync failed (HTTP ${response.statusCode}).',
        );
      }

      final respEnvelope = jsonDecode(response.body) as Map<String, dynamic>;
      final decrypted = LocalSyncCrypto.decryptPayload(
        envelope: respEnvelope,
        sharedSecretHex: secret,
      );
      if (decrypted == null) {
        return (
          ok: false,
          message: 'Encrypted response authentication failed — ignored safely.',
        );
      }

      final remoteSnap = jsonDecode(decrypted) as Map<String, dynamic>;
      final merged = LocalSyncMerger.mergeSnapshots(
        local: localSnap,
        remote: remoteSnap,
      );
      await _applyMergedSnapshot?.call(merged);
      _onStatusChanged?.call('Synced over Wi-Fi with ${peer.deviceName}');
      return (ok: true, message: 'Synced securely with ${peer.deviceName}.');
    } catch (e) {
      return (
        ok: false,
        message: 'Could not reach ${peer.deviceName} on local Wi-Fi.',
      );
    } finally {
      _syncingPeerIds.remove(peer.deviceId);
    }
  }

  /// Syncs with every paired device that is currently reachable on the LAN.
  Future<int> syncAllReachablePairedPeers() async {
    var synced = 0;
    for (final peer in _config.pairedDevices) {
      final res = await syncWithPairedPeer(peer);
      if (res.ok) synced++;
    }
    return synced;
  }

  Future<void> _handleHttpRequest(HttpRequest req) async {
    try {
      final path = req.uri.path;
      if (req.method == 'GET' && path == '/koshira/info') {
        await _writeJson(req.response, HttpStatus.ok, {
          'protocol': 'koshira-lan-v1',
          'deviceId': _config.deviceId,
          'deviceName': _config.deviceName,
          'fingerprint': _config.deviceFingerprint,
        });
        return;
      }

      if (req.method == 'POST' && path == '/koshira/pair') {
        await _handlePairRequest(req);
        return;
      }

      if (req.method == 'POST' && path == '/koshira/sync') {
        await _handleSyncRequest(req);
        return;
      }

      await _writeJson(
        req.response,
        HttpStatus.notFound,
        {'error': 'Not found'},
      );
    } catch (_) {
      try {
        await _writeJson(
          req.response,
          HttpStatus.badRequest,
          {'error': 'Malformed sync request'},
        );
      } catch (_) {}
    }
  }

  Future<void> _handlePairRequest(HttpRequest req) async {
    final currentPin = activePairingPin;
    if (currentPin == null) {
      await _writeJson(req.response, HttpStatus.forbidden, {
        'error': 'Pairing window is not open on this device.',
      });
      return;
    }

    final rawBody = await utf8.decoder.bind(req).join();
    final data = jsonDecode(rawBody) as Map<String, dynamic>;
    final suppliedPin = (data['pin'] as String? ?? '').trim();
    if (!LocalSyncCrypto.constantTimeEquals(suppliedPin, currentPin)) {
      await _writeJson(req.response, HttpStatus.forbidden, {
        'error': 'Invalid 6-digit pairing PIN.',
      });
      return;
    }

    final peerId = (data['deviceId'] as String? ?? '').trim();
    final peerName = (data['deviceName'] as String? ?? 'Koshira Device').trim();
    final peerFp = (data['fingerprint'] as String? ?? '').trim();
    final peerHost = (data['host'] as String? ??
            req.connectionInfo?.remoteAddress.address ??
            '')
        .trim();
    final peerPort = data['port'] as int? ?? 0;

    if (peerId.isEmpty) {
      await _writeJson(req.response, HttpStatus.badRequest, {
        'error': 'Missing peer deviceId.',
      });
      return;
    }

    // One-time pairing succeeds: mint 256-bit shared secret & close pairing window.
    final sharedSecret = LocalSyncCrypto.generateSharedSecretHex();
    final paired = PairedSyncDevice(
      deviceId: peerId,
      deviceName: peerName,
      fingerprint: peerFp.isNotEmpty
          ? peerFp
          : LocalSyncCrypto.computeDeviceFingerprint(peerId),
      lastHost: peerHost,
      lastPort: peerPort,
      pairedAt: DateTime.now(),
    );
    await secureStorage.writeLanPeerSecret(peerId, sharedSecret);
    await _onPeerPaired?.call(paired, sharedSecret);
    cancelPairingSession();

    await _writeJson(req.response, HttpStatus.ok, {
      'deviceId': _config.deviceId,
      'deviceName': _config.deviceName,
      'fingerprint': _config.deviceFingerprint,
      'sharedSecret': sharedSecret,
    });
  }

  Future<void> _handleSyncRequest(HttpRequest req) async {
    final rawBody = await utf8.decoder.bind(req).join();
    final envelope = jsonDecode(rawBody) as Map<String, dynamic>;
    final senderId = (envelope['senderId'] as String? ?? '').trim();

    // Reject any unpaired device immediately with HTTP 401
    final isPaired = _config.pairedDevices.any((d) => d.deviceId == senderId);
    if (senderId.isEmpty || !isPaired) {
      await _writeJson(req.response, HttpStatus.unauthorized, {
        'error': 'Unpaired device rejected automatically.',
      });
      return;
    }

    final secret = await secureStorage.readLanPeerSecret(senderId);
    if (secret.length != 64) {
      await _writeJson(req.response, HttpStatus.unauthorized, {
        'error': 'Device secret not found in secure storage.',
      });
      return;
    }

    // Verify authenticated MAC and decrypt
    final decrypted = LocalSyncCrypto.decryptPayload(
      envelope: envelope,
      sharedSecretHex: secret,
    );
    if (decrypted == null) {
      await _writeJson(req.response, HttpStatus.forbidden, {
        'error': 'Encrypted payload authentication failed.',
      });
      return;
    }

    final remoteSnap = jsonDecode(decrypted) as Map<String, dynamic>;
    final localSnap = _getSnapshot?.call() ?? <String, dynamic>{};
    final merged = LocalSyncMerger.mergeSnapshots(
      local: localSnap,
      remote: remoteSnap,
    );
    await _applyMergedSnapshot?.call(merged);

    final responseEnvelope = LocalSyncCrypto.encryptPayload(
      plaintextJson: jsonEncode(merged),
      sharedSecretHex: secret,
      senderDeviceId: _config.deviceId,
    );
    await _writeJson(req.response, HttpStatus.ok, responseEnvelope);
  }

  // --- Pure-Dart RFC 6762 mDNS Announcement & Discovery ---

  Future<void> _startMdns() async {
    try {
      _mdnsSocket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        mdnsPort,
        reuseAddress: true,
        reusePort: !Platform.isWindows,
      );
      _mdnsSocket!.broadcastEnabled = true;
      _mdnsSocket!.multicastHops = 255;
      try {
        _mdnsSocket!.joinMulticast(mdnsGroup);
      } catch (_) {}
      _mdnsSocket!.listen(
        _onMdnsEvent,
        onError: (_) {},
      );
    } catch (_) {
      // Fallback to ephemeral UDP socket if port 5353 is occupied by OS responder
      try {
        _mdnsSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        _mdnsSocket!.broadcastEnabled = true;
        _mdnsSocket!.listen(_onMdnsEvent, onError: (_) {});
      } catch (_) {
        _mdnsSocket = null;
      }
    }

    if (_mdnsSocket != null) {
      _sendMdnsAnnouncement();
      _sendMdnsQuery();
      _announceTimer?.cancel();
      _announceTimer = Timer.periodic(const Duration(seconds: 20), (_) {
        _sendMdnsAnnouncement();
        _sendMdnsQuery();
        _pruneStalePeers();
      });
    }
  }

  void _onMdnsEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    final dg = _mdnsSocket?.receive();
    if (dg == null) return;
    final parsed = parseMdnsAnnouncementPacket(dg.data, dg.address.address);
    if (parsed == null) return;
    if (parsed.deviceId == _config.deviceId) return;

    final isPaired =
        _config.pairedDevices.any((d) => d.deviceId == parsed.deviceId);
    final peer = parsed.copyWith(isPaired: isPaired);
    final existed = _discoveredPeers.containsKey(peer.deviceId);
    _discoveredPeers[peer.deviceId] = peer;
    _onPeersChanged?.call();

    // Auto-sync automatically when a paired device appears on the same Wi-Fi!
    if (isPaired && _config.autoSyncOnLan && !existed) {
      final matched = _config.pairedDevices
          .firstWhere((d) => d.deviceId == peer.deviceId);
      unawaited(syncWithPairedPeer(matched));
    }
  }

  void _pruneStalePeers() {
    final cutoff = DateTime.now().subtract(const Duration(minutes: 2));
    final before = _discoveredPeers.length;
    _discoveredPeers.removeWhere((_, p) => p.discoveredAt.isBefore(cutoff));
    if (_discoveredPeers.length != before) {
      _onPeersChanged?.call();
    }
  }

  void _sendMdnsQuery() {
    final sock = _mdnsSocket;
    if (sock == null) return;
    try {
      final pkt = buildMdnsQueryPacket();
      sock.send(pkt, mdnsGroup, mdnsPort);
    } catch (_) {}
  }

  void _sendMdnsAnnouncement() {
    final sock = _mdnsSocket;
    if (sock == null || _listeningPort <= 0 || _config.deviceId.isEmpty) return;
    try {
      final pkt = buildMdnsAnnouncementPacket(
        deviceId: _config.deviceId,
        deviceName: _config.deviceName,
        fingerprint: _config.deviceFingerprint,
        port: _listeningPort,
      );
      sock.send(pkt, mdnsGroup, mdnsPort);
    } catch (_) {}
  }

  /// Builds a standards-compliant mDNS PTR query packet for `_koshira-sync._tcp.local`.
  static Uint8List buildMdnsQueryPacket() {
    final b = BytesBuilder();
    // DNS Header: ID=0, Flags=0 (query), QDCOUNT=1, AN=0, NS=0, AR=0
    b.add([0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0]);
    b.add(_encodeDnsName(serviceType));
    // QTYPE = PTR (12), QCLASS = IN (1)
    b.add([0, 12, 0, 1]);
    return b.toBytes();
  }

  /// Builds an mDNS response packet carrying a TXT record for `_koshira-sync._tcp.local`.
  static Uint8List buildMdnsAnnouncementPacket({
    required String deviceId,
    required String deviceName,
    required String fingerprint,
    required int port,
  }) {
    final b = BytesBuilder();
    // DNS Header: ID=0, Flags=0x8400 (authoritative response), ANCOUNT=1
    b.add([0, 0, 0x84, 0x00, 0, 0, 0, 1, 0, 0, 0, 0]);
    b.add(_encodeDnsName(serviceType));
    // TYPE = TXT (16), CLASS = IN (1), TTL = 120s
    b.add([0, 16, 0, 1, 0, 0, 0, 120]);

    final txtEntries = [
      'id=$deviceId',
      'name=${deviceName.replaceAll('|', ' ')}',
      'fp=$fingerprint',
      'port=$port',
    ];
    final rdata = BytesBuilder();
    for (final entry in txtEntries) {
      final bytes = utf8.encode(entry);
      if (bytes.length < 255) {
        rdata.addByte(bytes.length);
        rdata.add(bytes);
      }
    }
    final rdBytes = rdata.toBytes();
    b.add([(rdBytes.length >> 8) & 0xFF, rdBytes.length & 0xFF]);
    b.add(rdBytes);
    return b.toBytes();
  }

  /// Parses an incoming mDNS TXT packet advertising `_koshira-sync._tcp.local`.
  static DiscoveredLanPeer? parseMdnsAnnouncementPacket(
    Uint8List data,
    String sourceIp,
  ) {
    if (data.length < 18) return null;
    final flags = (data[2] << 8) | data[3];
    if ((flags & 0x8000) == 0) return null; // Ignore queries
    final anCount = (data[6] << 8) | data[7];
    if (anCount < 1) return null;

    var offset = 12;
    final nameRes = _decodeDnsName(data, offset);
    if (nameRes == null || nameRes.$1 != serviceType) return null;
    offset = nameRes.$2;
    if (offset + 10 > data.length) return null;

    final rrType = (data[offset] << 8) | data[offset + 1];
    final rdLen = (data[offset + 8] << 8) | data[offset + 9];
    offset += 10;
    if (rrType != 16 || offset + rdLen > data.length) return null;

    final end = offset + rdLen;
    final kv = <String, String>{};
    while (offset < end) {
      final len = data[offset++];
      if (offset + len > end) break;
      final str = utf8.decode(data.sublist(offset, offset + len), allowMalformed: true);
      offset += len;
      final eq = str.indexOf('=');
      if (eq > 0) {
        kv[str.substring(0, eq)] = str.substring(eq + 1);
      }
    }

    final id = kv['id'] ?? '';
    final port = int.tryParse(kv['port'] ?? '') ?? 0;
    if (id.isEmpty || port <= 0) return null;
    return DiscoveredLanPeer(
      deviceId: id,
      deviceName: kv['name'] ?? 'Koshira Device',
      fingerprint: kv['fp'] ?? LocalSyncCrypto.computeDeviceFingerprint(id),
      host: sourceIp,
      port: port,
      discoveredAt: DateTime.now(),
    );
  }

  static Uint8List _encodeDnsName(String name) {
    final b = BytesBuilder();
    for (final label in name.split('.')) {
      final bytes = utf8.encode(label);
      b.addByte(bytes.length);
      b.add(bytes);
    }
    b.addByte(0);
    return b.toBytes();
  }

  static (String, int)? _decodeDnsName(Uint8List data, int offset) {
    final labels = <String>[];
    var pos = offset;
    while (pos < data.length) {
      final len = data[pos++];
      if (len == 0) return (labels.join('.'), pos);
      if ((len & 0xC0) != 0 || pos + len > data.length) return null;
      labels.add(utf8.decode(data.sublist(pos, pos + len), allowMalformed: true));
      pos += len;
    }
    return null;
  }

  static Future<String> _detectLanIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && !addr.address.startsWith('169.254.')) {
            return addr.address;
          }
        }
      }
    } catch (_) {}
    return '127.0.0.1';
  }

  static String? _extractErrorMessage(String raw) {
    try {
      final m = jsonDecode(raw);
      if (m is Map && m['error'] is String) return m['error'] as String;
    } catch (_) {}
    return null;
  }

  static Future<void> _writeJson(
    HttpResponse res,
    int statusCode,
    Map<String, dynamic> body,
  ) async {
    res.statusCode = statusCode;
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode(body));
    await res.close();
  }

  Future<void> stop() async {
    _announceTimer?.cancel();
    _announceTimer = null;
    _mdnsSocket?.close();
    _mdnsSocket = null;
    await _httpServer?.close(force: true);
    _httpServer = null;
    _listeningPort = 0;
    cancelPairingSession();
  }
}
