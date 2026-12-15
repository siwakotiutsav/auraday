class LoopbackOAuthResponse {
  final String? code;
  final String? state;
  final String? error;
  final String? errorDescription;
  final bool timedOut;
  final bool launchFailed;

  const LoopbackOAuthResponse({
    this.code,
    this.state,
    this.error,
    this.errorDescription,
    this.timedOut = false,
    this.launchFailed = false,
  });
}

Future<LoopbackOAuthResponse> runDesktopLoopbackOAuth({
  required Uri Function(String redirectUri) buildAuthUri,
  required Future<bool> Function(Uri authUri) launchBrowser,
}) async {
  return const LoopbackOAuthResponse(launchFailed: true);
}

bool get supportsDesktopLoopback => false;
