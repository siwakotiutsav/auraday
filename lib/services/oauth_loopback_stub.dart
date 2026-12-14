Future<String?> runDesktopLoopbackOAuth({
  required Uri Function(String redirectUri) buildAuthUri,
  required Future<bool> Function(Uri authUri) launchBrowser,
}) async {
  return null;
}

bool get supportsDesktopLoopback => false;
