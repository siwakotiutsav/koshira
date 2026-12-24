import 'package:flutter/foundation.dart';

/// Platform-aware compile-time OAuth & app configuration injected via
/// `--dart-define` in GitHub Actions or local builds.
///
/// OAuth Client IDs are public identifiers (safe to bundle in builds so users
/// get one-click "Sign in with Google" with zero manual configuration).
/// OAuth Client Secrets are NEVER stored in source code—inject them strictly
/// via GitHub Actions Secrets (`--dart-define=GOOGLE_CLIENT_SECRET=...`).
class AppConfig {
  static const String appName = 'Koshira';
  static const String appTagline = 'Daily Todo & AI Companion';
  static const String appMotto = 'Plan. Focus. Achieve.';
  static const String appAltTagline = 'Your AI Productivity Companion.';
  static const String appVersion = '5.1.0';
  static const String githubRepo = 'siwakotiutsav/koshira';

  /// Default Desktop (Windows / macOS / Linux) Google OAuth Client ID.
  static const String defaultDesktopGoogleClientId =
      '905343575740-au33pkgac5o5n3gdmvpmv13d84i5ecpr.apps.googleusercontent.com';

  /// Default Android Google OAuth Client ID (com.auraday.auraday).
  static const String defaultAndroidGoogleClientId =
      '905343575740-bm30khlevvns3nuq67qm9ss71qrgaqqt.apps.googleusercontent.com';

  /// Default iOS Google OAuth Client ID (com.auraday.auraday).
  static const String defaultIosGoogleClientId =
      '905343575740-mordctdpqenhr6grktfst4f715u6njk8.apps.googleusercontent.com';

  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: defaultDesktopGoogleClientId,
  );

  static const String googleClientIdAndroid = String.fromEnvironment(
    'GOOGLE_CLIENT_ID_ANDROID',
    defaultValue: defaultAndroidGoogleClientId,
  );

  static const String googleClientIdIos = String.fromEnvironment(
    'GOOGLE_CLIENT_ID_IOS',
    defaultValue: defaultIosGoogleClientId,
  );

  static const String googleClientIdDesktop = String.fromEnvironment(
    'GOOGLE_CLIENT_ID_DESKTOP',
    defaultValue: defaultDesktopGoogleClientId,
  );

  static const String googleClientIdWeb = String.fromEnvironment(
    'GOOGLE_CLIENT_ID_WEB',
    defaultValue: '',
  );

  static const String googleClientSecret = String.fromEnvironment(
    'GOOGLE_CLIENT_SECRET',
    defaultValue: '',
  );

  static const String outlookClientId = String.fromEnvironment(
    'OUTLOOK_CLIENT_ID',
    defaultValue: '',
  );

  static String get currentPlatformName {
    if (kIsWeb) return 'Web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
  }

  /// Resolves the bundled Google OAuth Client ID for the active platform.
  /// Always falls back to the built-in platform client ID even if an empty
  /// `--dart-define` was passed during a build.
  static String get platformGoogleClientId {
    if (kIsWeb) {
      if (googleClientIdWeb.trim().isNotEmpty) return googleClientIdWeb.trim();
      if (googleClientId.trim().isNotEmpty) return googleClientId.trim();
      return defaultDesktopGoogleClientId;
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => googleClientIdAndroid.trim().isNotEmpty
          ? googleClientIdAndroid.trim()
          : defaultAndroidGoogleClientId,
      TargetPlatform.iOS => googleClientIdIos.trim().isNotEmpty
          ? googleClientIdIos.trim()
          : defaultIosGoogleClientId,
      TargetPlatform.windows || TargetPlatform.macOS || TargetPlatform.linux =>
        googleClientIdDesktop.trim().isNotEmpty
            ? googleClientIdDesktop.trim()
            : (googleClientId.trim().isNotEmpty
                ? googleClientId.trim()
                : defaultDesktopGoogleClientId),
      TargetPlatform.fuchsia => googleClientId.trim().isNotEmpty
          ? googleClientId.trim()
          : defaultDesktopGoogleClientId,
    };
  }

  /// Derives the Google reversed-client-ID URL scheme required by iOS/Android
  /// native OAuth redirects when a mobile Client ID is configured.
  static String reversedClientIdScheme(String clientId) {
    final trimmed = clientId.trim();
    const suffix = '.apps.googleusercontent.com';
    if (trimmed.endsWith(suffix)) {
      final prefix = trimmed.substring(0, trimmed.length - suffix.length);
      return 'com.googleusercontent.apps.$prefix';
    }
    return 'com.auraday.app';
  }

  static String get platformGoogleRedirectUri {
    if (kIsWeb) return 'http://localhost';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS =>
        '${reversedClientIdScheme(googleClientIdIos)}:/oauth2redirect',
      TargetPlatform.android =>
        '${reversedClientIdScheme(googleClientIdAndroid)}:/oauth2redirect',
      _ => 'http://127.0.0.1',
    };
  }

  static bool get hasBundledGoogleAuth =>
      platformGoogleClientId.trim().isNotEmpty;
  static bool get hasBundledOutlookAuth => outlookClientId.trim().isNotEmpty;
}
