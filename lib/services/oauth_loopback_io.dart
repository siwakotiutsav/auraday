import 'dart:async';
import 'dart:io';

bool get supportsDesktopLoopback =>
    Platform.isWindows || Platform.isMacOS || Platform.isLinux;

Future<String?> runDesktopLoopbackOAuth({
  required Uri Function(String redirectUri) buildAuthUri,
  required Future<bool> Function(Uri authUri) launchBrowser,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final redirectUri = 'http://127.0.0.1:${server.port}/auraday/callback';
  final authUri = buildAuthUri(redirectUri);

  final launched = await launchBrowser(authUri);
  if (!launched) {
    await server.close(force: true);
    return null;
  }

  try {
    final request = await server.first.timeout(const Duration(minutes: 3));
    final code = request.uri.queryParameters['code'];
    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.html
      ..write('''
<!DOCTYPE html>
<html>
<head><title>AuraDay Connected</title></head>
<body style="font-family:sans-serif;background:#1A1033;color:#F5F3FF;display:flex;align-items:center;justify-content:center;height:100vh;margin:0;">
  <div style="text-align:center;padding:32px;border-radius:20px;background:#2E1065;max-width:420px;">
    <h2 style="margin:0 0 12px 0;">AuraDay Connected</h2>
    <p style="opacity:0.85;">${code != null ? 'Authorization received! You can close this tab and return to AuraDay.' : 'Authorization was cancelled. You can close this tab.'}</p>
  </div>
</body>
</html>
''');
    await request.response.close();
    return code;
  } on TimeoutException {
    return null;
  } finally {
    await server.close(force: true);
  }
}
