import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Pure-Dart authenticated encryption & device-pairing crypto for Koshira's
/// Same-Wi-Fi Auto-Sync. Works identically across Android, iOS, Windows x64/ARM64,
/// macOS, and Linux with zero native FFI dependencies.
///
/// Cipher construction (Encrypt-then-MAC):
/// - Random 128-bit nonce per message
/// - Independent encryption & MAC subkeys derived via HMAC-SHA256(secret, label|nonce)
/// - Stream cipher blocks generated via HMAC-SHA256(encKey, counter_be32)
/// - Full payload integrity & sender authentication via HMAC-SHA256(macKey, header|ciphertext)
/// - Constant-time tag comparison before decryption
class LocalSyncCrypto {
  static final Random _rng = Random.secure();

  /// Generates a 256-bit cryptographically random shared secret as 64 lowercase hex chars.
  static String generateSharedSecretHex() {
    final bytes = Uint8List(32);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = _rng.nextInt(256);
    }
    return _bytesToHex(bytes);
  }

  /// Generates a cryptographically random 6-digit pairing PIN (000000..999999).
  static String generatePairingPin() {
    final value = _rng.nextInt(1000000);
    return value.toString().padLeft(6, '0');
  }

  /// Computes a human-readable SHA-256 device fingerprint (e.g. `A3F1-9C20-4B8E`).
  static String computeDeviceFingerprint(String deviceId) {
    final digest = sha256.convert(utf8.encode('koshira-fp-v1:$deviceId')).toString().toUpperCase();
    return '${digest.substring(0, 4)}-${digest.substring(4, 8)}-${digest.substring(8, 12)}';
  }

  /// Constant-time string comparison to avoid timing side channels on PINs and MACs.
  static bool constantTimeEquals(String a, String b) {
    final ba = utf8.encode(a);
    final bb = utf8.encode(b);
    if (ba.length != bb.length) return false;
    var diff = 0;
    for (var i = 0; i < ba.length; i++) {
      diff |= ba[i] ^ bb[i];
    }
    return diff == 0;
  }

  /// Encrypts [plaintextJson] for [senderDeviceId] using [sharedSecretHex].
  static Map<String, dynamic> encryptPayload({
    required String plaintextJson,
    required String sharedSecretHex,
    required String senderDeviceId,
  }) {
    final secretBytes = _hexToBytes(sharedSecretHex);
    final nonceBytes = Uint8List(16);
    for (var i = 0; i < nonceBytes.length; i++) {
      nonceBytes[i] = _rng.nextInt(256);
    }
    final nonceHex = _bytesToHex(nonceBytes);

    final encKey = _deriveSubkey(secretBytes, 'koshira-enc-v1', nonceBytes);
    final macKey = _deriveSubkey(secretBytes, 'koshira-mac-v1', nonceBytes);

    final plaintextBytes = utf8.encode(plaintextJson);
    final cipherBytes = _xorKeystream(plaintextBytes, encKey);
    final ciphertextB64 = base64Encode(cipherBytes);

    final macInput = utf8.encode('v1|$senderDeviceId|$nonceHex|$ciphertextB64');
    final macHex = Hmac(sha256, macKey).convert(macInput).toString();

    return {
      'v': 1,
      'senderId': senderDeviceId,
      'nonce': nonceHex,
      'ciphertext': ciphertextB64,
      'mac': macHex,
    };
  }

  /// Verifies MAC and decrypts an authenticated LAN sync envelope.
  /// Returns `null` if authentication fails, secret is wrong, or payload is tampered.
  static String? decryptPayload({
    required Map<String, dynamic> envelope,
    required String sharedSecretHex,
  }) {
    try {
      if (envelope['v'] != 1) return null;
      final senderId = envelope['senderId'] as String? ?? '';
      final nonceHex = envelope['nonce'] as String? ?? '';
      final ciphertextB64 = envelope['ciphertext'] as String? ?? '';
      final macHex = envelope['mac'] as String? ?? '';
      if (senderId.isEmpty ||
          nonceHex.length != 32 ||
          ciphertextB64.isEmpty ||
          macHex.length != 64) {
        return null;
      }

      final secretBytes = _hexToBytes(sharedSecretHex);
      final nonceBytes = _hexToBytes(nonceHex);
      final encKey = _deriveSubkey(secretBytes, 'koshira-enc-v1', nonceBytes);
      final macKey = _deriveSubkey(secretBytes, 'koshira-mac-v1', nonceBytes);

      final macInput = utf8.encode('v1|$senderId|$nonceHex|$ciphertextB64');
      final expectedMac = Hmac(sha256, macKey).convert(macInput).toString();
      if (!constantTimeEquals(macHex, expectedMac)) {
        return null;
      }

      final cipherBytes = base64Decode(ciphertextB64);
      final plainBytes = _xorKeystream(cipherBytes, encKey);
      return utf8.decode(plainBytes);
    } catch (_) {
      return null;
    }
  }

  /// Builds a compact QR / copyable pairing payload containing host, port, PIN,
  /// and device fingerprint.
  static String buildPairingQrPayload({
    required String deviceId,
    required String deviceName,
    required String fingerprint,
    required String host,
    required int port,
    required String pin,
  }) {
    return jsonEncode({
      't': 'koshira_pair_v1',
      'id': deviceId,
      'n': deviceName,
      'fp': fingerprint,
      'h': host,
      'p': port,
      'pin': pin,
    });
  }

  /// Parses a scanned or pasted Koshira QR pairing payload.
  static Map<String, dynamic>? parsePairingQrPayload(String raw) {
    try {
      final decoded = jsonDecode(raw.trim());
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['t'] != 'koshira_pair_v1') return null;
      final id = decoded['id'] as String? ?? '';
      final host = decoded['h'] as String? ?? '';
      final port = decoded['p'] as int? ?? 0;
      final pin = decoded['pin'] as String? ?? '';
      if (id.isEmpty || host.isEmpty || port <= 0 || pin.length != 6) {
        return null;
      }
      return decoded;
    } catch (_) {
      return null;
    }
  }

  static String contentHash(String text) =>
      sha256.convert(utf8.encode(text)).toString();

  static List<int> _deriveSubkey(
    List<int> secret,
    String label,
    List<int> nonce,
  ) {
    return Hmac(sha256, secret)
        .convert([...utf8.encode(label), 0x00, ...nonce])
        .bytes;
  }

  static Uint8List _xorKeystream(List<int> input, List<int> encKey) {
    final out = Uint8List(input.length);
    final hmac = Hmac(sha256, encKey);
    var offset = 0;
    var counter = 0;
    while (offset < input.length) {
      final ctrBytes = Uint8List(4)
        ..[0] = (counter >> 24) & 0xFF
        ..[1] = (counter >> 16) & 0xFF
        ..[2] = (counter >> 8) & 0xFF
        ..[3] = counter & 0xFF;
      final block = hmac.convert(ctrBytes).bytes;
      final chunkLen = min(block.length, input.length - offset);
      for (var i = 0; i < chunkLen; i++) {
        out[offset + i] = input[offset + i] ^ block[i];
      }
      offset += chunkLen;
      counter++;
    }
    return out;
  }

  static String _bytesToHex(List<int> bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static Uint8List _hexToBytes(String hex) {
    final clean = hex.trim();
    final len = clean.length ~/ 2;
    final out = Uint8List(len);
    for (var i = 0; i < len; i++) {
      out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }
}
