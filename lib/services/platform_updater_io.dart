import 'dart:io';
import 'package:http/http.dart' as http;

/// Returns a platform + architecture hint used to pick the matching GitHub
/// Release asset (e.g. windows-arm64, windows-x64, linux-x64, macos, android, ios).
String detectPlatformAssetHint() {
  if (Platform.isWindows) {
    final arch = (Platform.environment['PROCESSOR_ARCHITECTURE'] ?? '')
        .toLowerCase();
    final wow = (Platform.environment['PROCESSOR_ARCHITEW6432'] ?? '')
        .toLowerCase();
    if (arch.contains('arm64') || wow.contains('arm64')) {
      return 'windows-arm64';
    }
    return 'windows-x64';
  }
  if (Platform.isLinux) return 'linux-x64';
  if (Platform.isMacOS) return 'macos';
  if (Platform.isAndroid) return 'android';
  if (Platform.isIOS) return 'ios';
  return 'generic';
}

Future<Directory> _resolveDownloadDirectory() async {
  final home = Platform.environment['USERPROFILE'] ??
      Platform.environment['HOME'] ??
      '';
  if (home.isNotEmpty) {
    final downloads = Directory('$home${Platform.pathSeparator}Downloads');
    if (await downloads.exists()) {
      return downloads;
    }
  }
  return Directory.systemTemp;
}

/// Downloads a GitHub Release installer/package to the user's Downloads (or
/// system temp) directory and streams progress updates to [onProgress].
Future<String?> downloadUpdateFile({
  required String url,
  required String filename,
  void Function(double progress)? onProgress,
}) async {
  final client = http.Client();
  try {
    final req = http.Request('GET', Uri.parse(url));
    req.headers['Accept'] = 'application/octet-stream';
    final resp = await client.send(req).timeout(const Duration(minutes: 5));
    if (resp.statusCode != 200) return null;

    final dir = await _resolveDownloadDirectory();
    final safeName = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}$safeName');
    final sink = file.openWrite();

    final total = resp.contentLength ?? 0;
    int received = 0;
    await for (final chunk in resp.stream) {
      sink.add(chunk);
      received += chunk.length;
      if (total > 0 && onProgress != null) {
        onProgress((received / total).clamp(0.0, 1.0));
      }
    }
    await sink.flush();
    await sink.close();
    onProgress?.call(1.0);
    return file.path;
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// Launches a downloaded Windows installer (.exe / .msix) after explicit user
/// confirmation, or opens the containing folder on Linux/macOS.
Future<bool> launchDownloadedInstaller(String filePath) async {
  try {
    if (Platform.isWindows) {
      await Process.start(
        'cmd',
        ['/c', 'start', '', filePath],
        mode: ProcessStartMode.detached,
      );
      return true;
    }
    if (Platform.isLinux) {
      final dir = File(filePath).parent.path;
      await Process.start('xdg-open', [dir], mode: ProcessStartMode.detached);
      return true;
    }
    if (Platform.isMacOS) {
      await Process.start('open', ['-R', filePath], mode: ProcessStartMode.detached);
      return true;
    }
    return false;
  } catch (_) {
    return false;
  }
}

Future<void> triggerWebAppReload() async {}
