import 'dart:io';

Process? _activeLinuxTts;

bool get isLinuxDesktop => Platform.isLinux;

Future<bool> speakWithLinuxFallback(String text) async {
  if (!Platform.isLinux) return false;
  await stopLinuxFallback();
  for (final cmd in [
    ['spd-say', '-w', text],
    ['espeak-ng', text],
    ['espeak', text],
  ]) {
    try {
      _activeLinuxTts = await Process.start(cmd.first, cmd.sublist(1));
      await _activeLinuxTts!.exitCode;
      _activeLinuxTts = null;
      return true;
    } catch (_) {
      continue;
    }
  }
  return false;
}

Future<void> stopLinuxFallback() async {
  _activeLinuxTts?.kill();
  _activeLinuxTts = null;
}
