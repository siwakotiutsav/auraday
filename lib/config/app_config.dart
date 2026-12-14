import 'package:flutter/foundation.dart';

/// Platform-aware compile-time OAuth & app configuration injected via
/// `--dart-define` in GitHub Actions or local builds.
class AppConfig {
  static const String appVersion = '2.0.0';
  static const String githubRepo = 'siwakotiutsav/auraday';

  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: '',
  );

  static const String googleClientIdAndroid = String.fromEnvironment(
    'GOOGLE_CLIENT_ID_ANDROID',
    defaultValue: '',
  );

  static const String googleClientIdIos = String.fromEnvironment(
    'GOOGLE_CLIENT_ID_IOS',
    defaultValue: '',
  );

  static const String googleClientIdDesktop = String.fromEnvironment(
    'GOOGLE_CLIENT_ID_DESKTOP',
    defaultValue: '',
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

  /// Resolves the best bundled Google OAuth Client ID for the active platform.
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

  static String get platformGoogleRedirectUri {
    if (kIsWeb) return 'https://siwakotiutsav.github.io/auraday/auth/callback';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS =>
        'com.auraday.app:/oauthredirect',
      _ => 'http://127.0.0.1:<dynamic-port>/auraday/callback',
    };
  }

  static bool get hasBundledGoogleAuth =>
      platformGoogleClientId.trim().isNotEmpty;
  static bool get hasBundledOutlookAuth => outlookClientId.trim().isNotEmpty;
}
