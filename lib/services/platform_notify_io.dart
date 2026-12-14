import 'dart:io';

/// Sends a lightweight native OS notification on Linux (`notify-send`) and
/// macOS (`osascript`), with zero native binary dependencies that break builds.
Future<void> dispatchOsNotification({
  required String title,
  required String body,
}) async {
  try {
    if (Platform.isLinux) {
      await Process.run('notify-send', ['-a', 'AuraDay', title, body]);
    } else if (Platform.isMacOS) {
      final safeTitle = title.replaceAll('"', '\\"');
      final safeBody = body.replaceAll('"', '\\"');
      await Process.run('osascript', [
        '-e',
        'display notification "$safeBody" with title "$safeTitle"',
      ]);
    }
  } catch (_) {
    // Gracefully fall back to AuraDay's in-app Notification Center banner.
  }
}
