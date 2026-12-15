import 'dart:async';
import 'dart:io';

bool get supportsDesktopLoopback =>
    Platform.isWindows || Platform.isMacOS || Platform.isLinux;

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

/// Runs an RFC 8252 loopback OAuth 2.0 callback server on `127.0.0.1:<port>`.
/// Ignores stray browser requests such as `/favicon.ico` and returns the exact
/// `code`, `state`, `error`, and `error_description` query parameters.
Future<LoopbackOAuthResponse> runDesktopLoopbackOAuth({
  required Uri Function(String redirectUri) buildAuthUri,
  required Future<bool> Function(Uri authUri) launchBrowser,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  // Google Desktop OAuth officially accepts RFC 8252 loopback `http://127.0.0.1:<port>`.
  final redirectUri = 'http://127.0.0.1:${server.port}';
  final authUri = buildAuthUri(redirectUri);

  final launched = await launchBrowser(authUri);
  if (!launched) {
    await server.close(force: true);
    return const LoopbackOAuthResponse(launchFailed: true);
  }

  final completer = Completer<LoopbackOAuthResponse>();
  StreamSubscription<HttpRequest>? sub;
  Timer? timeoutTimer;

  timeoutTimer = Timer(const Duration(minutes: 3), () {
    if (!completer.isCompleted) {
      completer.complete(const LoopbackOAuthResponse(timedOut: true));
    }
  });

  sub = server.listen((request) async {
    final path = request.uri.path;
    final params = request.uri.queryParameters;

    // Ignore automatic browser favicon/preflight requests so they don't abort OAuth.
    if (path == '/favicon.ico' ||
        (!params.containsKey('code') && !params.containsKey('error'))) {
      request.response.statusCode = HttpStatus.noContent;
      await request.response.close();
      return;
    }

    final code = params['code'];
    final state = params['state'];
    final error = params['error'];
    final errorDesc = params['error_description'];
    final isSuccess = code != null && code.isNotEmpty;

    final title = isSuccess ? 'Koshira Connected' : 'Sign-In Not Completed';
    final message = isSuccess
        ? 'Authorization received! You can close this browser tab and return to Koshira.'
        : (error == 'access_denied'
            ? 'Google sign-in was cancelled or access was denied. You can close this tab and return to Koshira.'
            : 'Google sign-in could not be completed (${error ?? 'cancelled'}). You can close this tab.');

    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.html
      ..write('''
<!DOCTYPE html>
<html>
<head><meta charset="utf-8"><title>$title</title></head>
<body style="font-family:system-ui,-apple-system,sans-serif;background:#1A1033;color:#F5F3FF;display:flex;align-items:center;justify-content:center;height:100vh;margin:0;">
  <div style="text-align:center;padding:32px;border-radius:20px;background:#2E1065;max-width:440px;box-shadow:0 16px 40px rgba(0,0,0,0.4);">
    <h2 style="margin:0 0 12px 0;">$title</h2>
    <p style="opacity:0.9;line-height:1.5;">$message</p>
  </div>
</body>
</html>
''');
    await request.response.close();

    if (!completer.isCompleted) {
      completer.complete(
        LoopbackOAuthResponse(
          code: code,
          state: state,
          error: error,
          errorDescription: errorDesc,
        ),
      );
    }
  });

  try {
    return await completer.future;
  } finally {
    timeoutTimer.cancel();
    await sub.cancel();
    await server.close(force: true);
  }
}
