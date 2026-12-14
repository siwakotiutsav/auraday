/// Compile-time OAuth configuration injected via `--dart-define` in GitHub Actions
/// (or local builds) so end-users get one-click "Continue with Google" without
/// manually entering API client IDs.
class AppConfig {
  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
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

  static bool get hasBundledGoogleAuth => googleClientId.trim().isNotEmpty;
  static bool get hasBundledOutlookAuth => outlookClientId.trim().isNotEmpty;
}
