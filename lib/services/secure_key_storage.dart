import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Platform secure storage for user-supplied BYOK credentials (Android Keystore
/// EncryptedSharedPreferences, Windows DPAPI, iOS/macOS Keychain, Linux Secret Service).
/// Never hardcodes any API key; falls back cleanly to in-memory map in headless tests.
class SecureKeyStorage {
  static const _kGeminiApiKey = 'koshira_gemini_byok_api_key_v1';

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

  Future<String> readGeminiApiKey() async {
    try {
      final val = await _secure
          .read(key: _kGeminiApiKey)
          .timeout(const Duration(seconds: 2));
      if (val != null) return sanitizeApiKey(val);
    } on MissingPluginException {
      return sanitizeApiKey(_memoryFallback[_kGeminiApiKey] ?? '');
    } catch (_) {
      return sanitizeApiKey(_memoryFallback[_kGeminiApiKey] ?? '');
    }
    return '';
  }

  Future<void> writeGeminiApiKey(String apiKey) async {
    final trimmed = sanitizeApiKey(apiKey);
    _memoryFallback[_kGeminiApiKey] = trimmed;
    try {
      if (trimmed.isEmpty) {
        await _secure
            .delete(key: _kGeminiApiKey)
            .timeout(const Duration(seconds: 2));
      } else {
        await _secure
            .write(key: _kGeminiApiKey, value: trimmed)
            .timeout(const Duration(seconds: 2));
      }
    } on MissingPluginException {
      // Headless / test environment fallback
    } catch (_) {
      // Keep memory copy if OS keyring is unavailable
    }
  }

  Future<void> deleteGeminiApiKey() => writeGeminiApiKey('');
}
