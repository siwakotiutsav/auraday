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
  static const String appVersion = '2.7.0';
  static const String githubRepo = 'siwakotiutsav/auraday';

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

  static const String defaultGeminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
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
  static String get platformGoogleClientId {
    if (kIsWeb) {
      return googleClientIdWeb.isNotEmpty ? googleClientIdWeb : googleClientId;
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => googleClientIdAndroid.isNotEmpty
          ? googleClientIdAndroid
          : googleClientId,
      TargetPlatform.iOS =>
        googleClientIdIos.isNotEmpty ? googleClientIdIos : googleClientId,
      TargetPlatform.windows || TargetPlatform.macOS || TargetPlatform.linux =>
        googleClientIdDesktop.isNotEmpty
            ? googleClientIdDesktop
            : googleClientId,
      TargetPlatform.fuchsia => googleClientId,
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
    if (kIsWeb) return 'https://siwakotiutsav.github.io/auraday/auth/callback';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS =>
        '${reversedClientIdScheme(googleClientIdIos)}:/oauthredirect',
      TargetPlatform.android =>
        '${reversedClientIdScheme(googleClientIdAndroid)}:/oauthredirect',
      _ => 'http://127.0.0.1:<dynamic-port>/auraday/callback',
    };
  }

  static bool get hasBundledGoogleAuth =>
      platformGoogleClientId.trim().isNotEmpty;
  static bool get hasBundledOutlookAuth => outlookClientId.trim().isNotEmpty;
}
