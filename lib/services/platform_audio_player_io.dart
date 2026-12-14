import 'dart:io';
import 'dart:typed_data';

Process? _activePlayer;

Directory _cacheDir() {
  final dir = Directory('${Directory.systemTemp.path}${Platform.pathSeparator}auraday_voice_cache');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  return dir;
}

Future<String?> getCachedAudioPath(String cacheKey) async {
  try {
    final file = File('${_cacheDir().path}${Platform.pathSeparator}$cacheKey.wav');
    if (file.existsSync() && file.lengthSync() > 44) {
      return file.path;
    }
  } catch (_) {}
  return null;
}

Future<String?> saveCachedAudioBytes(String cacheKey, Uint8List bytes) async {
  try {
    if (bytes.length <= 44) return null;
    final file = File('${_cacheDir().path}${Platform.pathSeparator}$cacheKey.wav');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  } catch (_) {
    return null;
  }
}

Future<bool> playAudioFile(String filePath, {double volume = 1.0}) async {
  await stopAudioFilePlayback();
  try {
    if (Platform.isWindows) {
      final escaped = filePath.replaceAll("'", "''");
      _activePlayer = await Process.start('powershell', [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        "(New-Object Media.SoundPlayer '$escaped').PlaySync()",
      ]);
      final code = await _activePlayer!.exitCode;
      _activePlayer = null;
      return code == 0;
    } else if (Platform.isMacOS) {
      _activePlayer = await Process.start('afplay', [
        '-v',
        volume.clamp(0.0, 1.0).toStringAsFixed(2),
        filePath,
      ]);
      final code = await _activePlayer!.exitCode;
      _activePlayer = null;
      return code == 0;
    } else if (Platform.isLinux) {
      for (final cmd in [
        ['paplay', filePath],
        ['aplay', '-q', filePath],
      ]) {
        try {
          _activePlayer = await Process.start(cmd.first, cmd.sublist(1));
          final code = await _activePlayer!.exitCode;
          _activePlayer = null;
          if (code == 0) return true;
        } catch (_) {
          continue;
        }
      }
    }
  } catch (_) {
    _activePlayer = null;
  }
  return false;
}

Future<void> stopAudioFilePlayback() async {
  _activePlayer?.kill();
  _activePlayer = null;
}

Future<bool> synthesizeWithPiperCli({
  required String executablePath,
  required String modelPath,
  required String text,
  required String outputWavPath,
  double lengthScale = 1.0,
}) async {
  try {
    if (modelPath.trim().isEmpty || !File(modelPath).existsSync()) {
      return false;
    }
    final proc = await Process.start(executablePath, [
      '--model',
      modelPath,
      '--output_file',
      outputWavPath,
      '--length_scale',
      lengthScale.clamp(0.5, 2.0).toStringAsFixed(2),
    ]);
    proc.stdin.writeln(text);
    await proc.stdin.close();
    final code = await proc.exitCode.timeout(const Duration(seconds: 20));
    return code == 0 && File(outputWavPath).existsSync();
  } catch (_) {
    return false;
  }
}

/// Attempts native offline OS speech recognition on Windows via System.Speech.
/// Returns recognized text or null if unavailable/silent so UI falls back smoothly.
Future<String?> captureLocalSpeechToText({int timeoutSeconds = 6}) async {
  if (!Platform.isWindows) return null;
  try {
    final script = '''
Add-Type -AssemblyName System.Speech
\$rec = New-Object System.Speech.Recognition.SpeechRecognitionEngine
\$rec.SetInputToDefaultAudioDevice()
\$rec.LoadGrammar((New-Object System.Speech.Recognition.DictationGrammar))
\$res = \$rec.Recognize([TimeSpan]::FromSeconds($timeoutSeconds))
if (\$res -ne \$null) { Write-Output \$res.Text }
\$rec.Dispose()
''';
    final res = await Process.run('powershell', [
      '-NoProfile',
      '-NonInteractive',
      '-Command',
      script,
    ]).timeout(Duration(seconds: timeoutSeconds + 4));
    if (res.exitCode == 0) {
      final text = (res.stdout as String).trim();
      return text.isNotEmpty ? text : null;
    }
  } catch (_) {}
  return null;
}

Future<int> clearVoiceAudioCache() async {
  try {
    final dir = _cacheDir();
    final files = dir.listSync().whereType<File>().toList();
    for (final f in files) {
      f.deleteSync();
    }
    return files.length;
  } catch (_) {
    return 0;
  }
}

Future<int> getVoiceAudioCacheCount() async {
  try {
    return _cacheDir().listSync().whereType<File>().length;
  } catch (_) {
    return 0;
  }
}
