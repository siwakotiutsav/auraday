import 'dart:js_interop';

@JS('auradayReloadForUpdate')
external JSPromise<JSAny?>? _auradayReloadForUpdate();

@JS('window.location.reload')
external void _windowLocationReload();

String detectPlatformAssetHint() => 'web';

Future<String?> downloadUpdateFile({
  required String url,
  required String filename,
  void Function(double progress)? onProgress,
}) async =>
    null;

Future<bool> launchDownloadedInstaller(String filePath) async => false;

Future<void> triggerWebAppReload() async {
  try {
    final promise = _auradayReloadForUpdate();
    if (promise != null) {
      await promise.toDart;
      return;
    }
  } catch (_) {}
  _windowLocationReload();
}
