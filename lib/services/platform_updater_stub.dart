/// Stub fallback for platforms without direct file download.
String detectPlatformAssetHint() => 'generic';

Future<String?> downloadUpdateFile({
  required String url,
  required String filename,
  void Function(double progress)? onProgress,
}) async =>
    null;

Future<bool> launchDownloadedInstaller(String filePath) async => false;
