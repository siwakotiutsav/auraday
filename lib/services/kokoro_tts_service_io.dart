import 'dart:io';
import 'package:flutter/services.dart';
import '../models/models.dart';

/// Built-in Offline **Kokoro TTS** engine manager bundled with Koshira.
///
/// Supports strictly two built-in voices (`af_heart` Female and `am_michael` Male)
/// with **zero additional downloads required**:
/// - **Lazy loading:** Kokoro assets and synthesis processes load ONLY when
///   speech is actively generated.
/// - **Idle resource release:** Never runs continuously; immediately cleans up
///   temporary speech buffers and process handles once playback ends to minimize
///   CPU and battery usage.
/// - **Automatic fallback:** Returns `false` if offline synthesis is unavailable
///   on the host device so `KoshiraVoiceService` seamlessly falls back to
///   Device/System Voice.
class KokoroTtsService {
  static const String modelAssetPath =
      'assets/kokoro/kokoro-v1.0-quantized.onnx';
  static const String modelFileName = 'kokoro-v1.0-quantized.onnx';

  Process? _activePlayback;
  bool _isEngineLoaded = false;

  /// True ONLY while Kokoro is actively synthesizing or playing speech.
  bool get isEngineLoaded => _isEngineLoaded;

  Directory _runtimeCacheDir() => Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}koshira_kokoro_runtime',
      );

  /// Verifies that the bundled Kokoro voice asset (`af_heart.bin` or `am_michael.bin`)
  /// is available inside the application bundle with zero download required.
  Future<bool> hasBundledVoiceAsset(KokoroVoicePack pack) async {
    try {
      final data = await rootBundle.load(pack.assetPath);
      return data.lengthInBytes > 0;
    } catch (_) {
      return false;
    }
  }

  /// Lazily extracts a bundled Flutter asset to the runtime cache only if not
  /// already extracted, returning `null` if the asset is unavailable.
  Future<File?> _ensureExtractedAsset(String assetPath, String fileName) async {
    try {
      final dir = _runtimeCacheDir();
      if (!dir.existsSync()) {
        await dir.create(recursive: true);
      }
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      if (file.existsSync() && file.lengthSync() > 0) {
        return file;
      }
      final bytes = await rootBundle.load(assetPath);
      await file.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
      return file;
    } catch (_) {
      return null;
    }
  }

  /// Lazily loads Kokoro ONLY during speech generation, synthesizes + plays
  /// audio using the bundled voice (`af_heart` or `am_michael`), and releases
  /// resources immediately when idle.
  Future<bool> speakOffline({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
  }) async {
    _isEngineLoaded = true;
    File? outWav;
    try {
      final voiceFile = await _ensureExtractedAsset(
        pack.assetPath,
        '${pack.voiceId}.bin',
      );
      final modelFile = await _ensureExtractedAsset(
        modelAssetPath,
        modelFileName,
      );
      if (voiceFile == null || modelFile == null) {
        return false;
      }

      outWav = File(
        '${_runtimeCacheDir().path}${Platform.pathSeparator}speech_${DateTime.now().millisecondsSinceEpoch}.wav',
      );
      final speed = (speechRate * 2.08).clamp(0.75, 1.35).toStringAsFixed(2);

      final synth = await Process.run(
        'kokoro-tts',
        [
          '--model',
          modelFile.path,
          '--voices',
          voiceFile.path,
          '--voice',
          pack.voiceId,
          '--speed',
          speed,
          '--output',
          outWav.path,
          text,
        ],
      ).timeout(const Duration(seconds: 12));

      if (synth.exitCode != 0 ||
          !outWav.existsSync() ||
          outWav.lengthSync() < 44) {
        return false;
      }

      return await _playWavFile(outWav.path);
    } catch (_) {
      return false;
    } finally {
      try {
        if (outWav != null && outWav.existsSync()) {
          await outWav.delete();
        }
      } catch (_) {}
      await releaseIdleResources();
    }
  }

  Future<bool> _playWavFile(String wavPath) async {
    await stop();
    try {
      if (Platform.isWindows) {
        final escaped = wavPath.replaceAll("'", "''");
        _activePlayback = await Process.start('powershell.exe', [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          "(New-Object Media.SoundPlayer '$escaped').PlaySync()",
        ]);
      } else if (Platform.isMacOS) {
        _activePlayback = await Process.start('afplay', [wavPath]);
      } else if (Platform.isLinux) {
        _activePlayback = await Process.start('aplay', [wavPath]);
      } else {
        return false;
      }
      final code = await _activePlayback!.exitCode;
      _activePlayback = null;
      return code == 0;
    } catch (_) {
      _activePlayback = null;
      return false;
    }
  }

  /// Releases active handles and marks the engine idle so Kokoro uses zero CPU
  /// and battery when not actively generating speech.
  Future<void> releaseIdleResources() async {
    try {
      _activePlayback?.kill();
    } catch (_) {}
    _activePlayback = null;
    _isEngineLoaded = false;
  }

  Future<void> stop() => releaseIdleResources();
}
