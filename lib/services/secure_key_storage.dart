import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Platform secure storage for user-supplied BYOK credentials AND paired
/// Same-Wi-Fi LAN sync shared secrets (Android Keystore EncryptedSharedPreferences,
/// Windows DPAPI, iOS/macOS Keychain, Linux Secret Service).
/// Never hardcodes any secret; falls back cleanly to in-memory map in headless tests.
class SecureKeyStorage {
  static const _kGeminiApiKey = 'koshira_gemini_byok_api_key_v1';
  static const _kLanPeerSecretPrefix = 'koshira_lan_peer_secret_v1_';

  /// Trims whitespace/quotes/newlines and strips any trailing `#` fragment.
  static String sanitizeApiKey(String raw) {
    var cleaned = raw.trim();
    if (cleaned.isEmpty) return '';
    final hashIdx = cleaned.indexOf('#');
    if (hashIdx >= 0) {
      cleaned = cleaned.substring(0, hashIdx);
    }
    return cleaned
        .replaceAll('"', '')
        .replaceAll("'", '')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
  }

  /// Masks an API key as `...XXXX` so raw credentials never appear in UI banners.
  static String maskApiKey(String raw) {
    final clean = sanitizeApiKey(raw);
    if (clean.isEmpty) return '';
    if (clean.length <= 4) return '****';
    return '...${clean.substring(clean.length - 4)}';
  }

  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  final Map<String, String> _memoryFallback = {};

  Future<String> _readRaw(String key) async {
    try {
      final val = await _secure
          .read(key: key)
          .timeout(const Duration(seconds: 2));
      if (val != null) return val;
    } on MissingPluginException {
      return _memoryFallback[key] ?? '';
    } catch (_) {
      return _memoryFallback[key] ?? '';
    }
    return _memoryFallback[key] ?? '';
  }

  Future<void> _writeRaw(String key, String value) async {
    if (value.isEmpty) {
      _memoryFallback.remove(key);
    } else {
      _memoryFallback[key] = value;
    }
    try {
      if (value.isEmpty) {
        await _secure.delete(key: key).timeout(const Duration(seconds: 2));
      } else {
        await _secure
            .write(key: key, value: value)
            .timeout(const Duration(seconds: 2));
      }
    } on MissingPluginException {
      // Headless / test environment fallback
    } catch (_) {
      // Keep memory copy if OS keyring is unavailable
    }
  }

  Future<String> readGeminiApiKey() async =>
      sanitizeApiKey(await _readRaw(_kGeminiApiKey));

  Future<void> writeGeminiApiKey(String apiKey) =>
      _writeRaw(_kGeminiApiKey, sanitizeApiKey(apiKey));

  Future<void> deleteGeminiApiKey() => writeGeminiApiKey('');

  /// Reads the 256-bit shared secret for a paired Same-Wi-Fi peer from OS secure storage.
  Future<String> readLanPeerSecret(String deviceId) async =>
      (await _readRaw('$_kLanPeerSecretPrefix$deviceId')).trim();

  /// Stores the 256-bit shared secret for a paired Same-Wi-Fi peer in OS secure storage.
  Future<void> writeLanPeerSecret(String deviceId, String secretHex) =>
      _writeRaw('$_kLanPeerSecretPrefix$deviceId', secretHex.trim());

  /// Deletes the stored shared secret when a paired device is unpaired/revoked.
  Future<void> deleteLanPeerSecret(String deviceId) =>
      _writeRaw('$_kLanPeerSecretPrefix$deviceId', '');
}
