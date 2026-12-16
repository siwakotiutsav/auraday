import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/services.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;
import '../models/models.dart';
import 'device_bridge.dart';

class KokoroSynthesisResult {
  final bool success;
  final String? wavPath;
  final int synthesisMs;
  final double durationSec;
  final int sampleRate;
  final String? error;

  const KokoroSynthesisResult({
    required this.success,
    this.wavPath,
    this.synthesisMs = 0,
    this.durationSec = 0,
    this.sampleRate = 24000,
    this.error,
  });
}

/// Top-level isolate worker that runs real in-process Kokoro ONNX inference via
/// `sherpa_onnx` (`model.int8.onnx` + `voices.bin` + `tokens.txt` + lexicons),
/// writes a 24 kHz mono PCM WAV file, and immediately calls `tts.free()` so
/// zero ONNX Runtime memory or CPU stays resident when idle.
KokoroSynthesisResult _runKokoroInIsolate({
  required String modelPath,
  required String voicesPath,
  required String tokensPath,
  required String lexiconPaths,
  required String text,
  required int sid,
  required double speed,
  required String outputWavPath,
  required int numThreads,
  String? windowsOrtDllPath,
}) {
  final sw = Stopwatch()..start();
  sherpa_onnx.OfflineTts? tts;
  try {
    // CRITICAL FOR WINDOWS 11 (x64 & Snapdragon X Elite ARM64):
    // Windows 11 ships an older C:\Windows\System32\onnxruntime.dll (v1.17.1)
    // that shadows sherpa_onnx's v1.28.0 onnxruntime.dll unless we explicitly
    // preload the bundled DLL from the app's executable directory first.
    String? windowsDllDir;
    if (Platform.isWindows) {
      final candidatePaths = <String>[
        if (windowsOrtDllPath != null && windowsOrtDllPath.isNotEmpty)
          windowsOrtDllPath,
        '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}onnxruntime.dll',
      ];
      for (final dllPath in candidatePaths) {
        final f = File(dllPath);
        if (f.existsSync()) {
          DynamicLibrary.open(dllPath);
          final dir = f.parent.path;
          if (File('$dir${Platform.pathSeparator}sherpa-onnx-c-api.dll')
              .existsSync()) {
            windowsDllDir = dir;
          }
          break;
        }
      }
    }

    sherpa_onnx.initBindings(windowsDllDir);

    final config = sherpa_onnx.OfflineTtsConfig(
      model: sherpa_onnx.OfflineTtsModelConfig(
        kokoro: sherpa_onnx.OfflineTtsKokoroModelConfig(
          model: modelPath,
          voices: voicesPath,
          tokens: tokensPath,
          lexicon: lexiconPaths,
        ),
        numThreads: numThreads,
        debug: false,
        provider: 'cpu',
      ),
      maxNumSentences: 1,
    );

    tts = sherpa_onnx.OfflineTts(config);
    final audio = tts.generateWithConfig(
      text: text,
      config: sherpa_onnx.OfflineTtsGenerationConfig(
        sid: sid,
        speed: speed,
      ),
    );

    if (audio.samples.isEmpty || audio.sampleRate <= 0) {
      return KokoroSynthesisResult(
        success: false,
        synthesisMs: sw.elapsedMilliseconds,
        error: 'Kokoro generated empty audio samples.',
      );
    }

    final wrote = sherpa_onnx.writeWave(
      filename: outputWavPath,
      samples: audio.samples,
      sampleRate: audio.sampleRate,
    );
    sw.stop();

    if (!wrote || !File(outputWavPath).existsSync()) {
      return KokoroSynthesisResult(
        success: false,
        synthesisMs: sw.elapsedMilliseconds,
        error: 'Failed to write synthesized WAV file.',
      );
    }

    return KokoroSynthesisResult(
      success: true,
      wavPath: outputWavPath,
      synthesisMs: sw.elapsedMilliseconds,
      durationSec: audio.samples.length / audio.sampleRate,
      sampleRate: audio.sampleRate,
    );
  } catch (e) {
    return KokoroSynthesisResult(
      success: false,
      synthesisMs: sw.elapsedMilliseconds,
      error: '$e',
    );
  } finally {
    // Always release native ONNX Runtime session immediately after synthesis!
    try {
      tts?.free();
    } catch (_) {}
  }
}

/// Built-in Offline **Kokoro TTS** engine powered natively in-process by
/// **`sherpa_onnx` (`kokoro-int8-multi-lang-v1_0`)** across:
/// - **Android (ARM64 / Pixel 10 Pro, armeabi-v7a, x86_64)**
/// - **Windows ARM64 (Snapdragon X Elite) & Windows x64**
/// - **macOS, iOS, and Ubuntu Linux**
///
/// Supports strictly `af_heart` (`sid=3`) and `am_michael` (`sid=16`):
/// - **Zero downloads required** in release builds (bundled in `assets/kokoro/`).
/// - **Lazy loading & immediate idle release**: runs inside an isolate per
///   utterance and calls `tts.free()` immediately when finished.
/// - **Honest diagnostics**: reports exact synthesis latency/sample rate or
///   the exact fallback cause if anything fails.
class KokoroTtsService {
  static const String modelAssetPath = 'assets/kokoro/model.int8.onnx';
  static const String voicesAssetPath = 'assets/kokoro/voices.bin';
  static const String tokensAssetPath = 'assets/kokoro/tokens.txt';
  static const String usLexiconAssetPath = 'assets/kokoro/lexicon-us-en.txt';
  static const String customLexiconAssetPath =
      'assets/kokoro/lexicon-koshira.txt';

  bool _isEngineLoaded = false;
  String _lastDiagnostic = 'Kokoro TTS idle (loads lazily on speech)';
  String? _lastError;
  String? _cachedModelDir;

  /// True ONLY while Kokoro is actively synthesizing or playing speech.
  bool get isEngineLoaded => _isEngineLoaded;
  String get lastDiagnostic => _lastDiagnostic;
  String? get lastError => _lastError;

  /// Verifies that the bundled Kokoro voice asset (`af_heart.bin` / `am_michael.bin`)
  /// or `tokens.txt` is present in the Flutter bundle.
  Future<bool> hasBundledVoiceAsset(KokoroVoicePack pack) async {
    try {
      final data = await rootBundle.load(pack.assetPath);
      if (data.lengthInBytes > 0) return true;
    } catch (_) {}
    try {
      final tokens = await rootBundle.load(tokensAssetPath);
      return tokens.lengthInBytes > 0;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _extractAssetIfMissing(String assetPath, File target) async {
    if (target.existsSync() && target.lengthSync() > 0) {
      return true;
    }
    try {
      final data = await rootBundle.load(assetPath);
      await target.parent.create(recursive: true);
      final tmp = File('${target.path}.part');
      await tmp.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      if (target.existsSync()) {
        await target.delete();
      }
      await tmp.rename(target.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Extracts the bundled Kokoro ONNX model, voice table, tokens, and lexicons
  /// once into the app's cache directory (0 ms on subsequent calls).
  Future<({String? dir, String? error})> _prepareModelDirectory({
    String? overrideModelDir,
  }) async {
    if (overrideModelDir != null && overrideModelDir.isNotEmpty) {
      return (dir: overrideModelDir, error: null);
    }
    if (_cachedModelDir != null &&
        File('$_cachedModelDir${Platform.pathSeparator}model.int8.onnx')
            .existsSync()) {
      return (dir: _cachedModelDir, error: null);
    }

    final baseCache = await DeviceBridge.getAppCacheDir();
    final dirPath = '$baseCache${Platform.pathSeparator}kokoro_v1_0';
    final sep = Platform.pathSeparator;

    final requiredFiles = [
      (modelAssetPath, File('$dirPath${sep}model.int8.onnx'), 'model.int8.onnx'),
      (voicesAssetPath, File('$dirPath${sep}voices.bin'), 'voices.bin'),
      (tokensAssetPath, File('$dirPath${sep}tokens.txt'), 'tokens.txt'),
      (
        usLexiconAssetPath,
        File('$dirPath${sep}lexicon-us-en.txt'),
        'lexicon-us-en.txt',
      ),
    ];

    for (final item in requiredFiles) {
      final ok = await _extractAssetIfMissing(item.$1, item.$2);
      if (!ok) {
        return (
          dir: null,
          error: 'Bundled Kokoro asset missing: ${item.$3}',
        );
      }
    }

    // Optional Koshira custom pronunciation lexicon
    await _extractAssetIfMissing(
      customLexiconAssetPath,
      File('$dirPath${sep}lexicon-koshira.txt'),
    );

    _cachedModelDir = dirPath;
    return (dir: dirPath, error: null);
  }

  /// Synthesizes [text] with built-in Kokoro ONNX (`af_heart` sid=3 or
  /// `am_michael` sid=16) inside a background isolate and writes a 24 kHz WAV.
  Future<KokoroSynthesisResult> synthesizeToWavFile({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
    required String outputWavPath,
    String? overrideModelDir,
    String? overrideOrtDllPath,
  }) async {
    final prep = await _prepareModelDirectory(
      overrideModelDir: overrideModelDir,
    );
    if (prep.dir == null) {
      _lastError = prep.error;
      _lastDiagnostic = prep.error ?? 'Kokoro model assets unavailable';
      return KokoroSynthesisResult(success: false, error: _lastError);
    }

    final sep = Platform.pathSeparator;
    final dir = prep.dir!;
    final modelPath = '$dir${sep}model.int8.onnx';
    final voicesPath = '$dir${sep}voices.bin';
    final tokensPath = '$dir${sep}tokens.txt';
    final usLexPath = '$dir${sep}lexicon-us-en.txt';
    final customLexFile = File('$dir${sep}lexicon-koshira.txt');
    final lexiconPaths = customLexFile.existsSync()
        ? '$usLexPath,${customLexFile.path}'
        : usLexPath;

    // Convert flutter_tts rate (0.35..0.65) -> Kokoro speed (0.75..1.35)
    final speed = (speechRate * 2.08).clamp(0.75, 1.35);
    final threads = Platform.numberOfProcessors.clamp(2, 4);

    final result = await Isolate.run(
      () => _runKokoroInIsolate(
        modelPath: modelPath,
        voicesPath: voicesPath,
        tokensPath: tokensPath,
        lexiconPaths: lexiconPaths,
        text: text,
        sid: pack.speakerId,
        speed: speed,
        outputWavPath: outputWavPath,
        numThreads: threads,
        windowsOrtDllPath: overrideOrtDllPath,
      ),
    );

    if (result.success) {
      _lastError = null;
      _lastDiagnostic =
          'Kokoro ${pack.voiceId} (${result.sampleRate ~/ 1000} kHz · ${result.durationSec.toStringAsFixed(1)}s audio in ${result.synthesisMs}ms)';
    } else {
      _lastError = result.error;
      _lastDiagnostic = 'Kokoro failed: ${result.error ?? 'unknown error'}';
    }
    return result;
  }

  /// Lazily synthesizes [text] using built-in Kokoro ONNX (`af_heart` or
  /// `am_michael`), plays the 24 kHz WAV natively on Android / iOS / Windows /
  /// macOS / Linux, and releases all resources immediately when idle.
  Future<bool> speakOffline({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
  }) async {
    _isEngineLoaded = true;
    File? outWav;
    try {
      final cacheBase = await DeviceBridge.getAppCacheDir();
      final sep = Platform.pathSeparator;
      final outDir = Directory('$cacheBase${sep}kokoro_audio');
      if (!outDir.existsSync()) {
        await outDir.create(recursive: true);
      }
      outWav = File(
        '${outDir.path}${sep}koshira_${DateTime.now().millisecondsSinceEpoch}.wav',
      );

      final synth = await synthesizeToWavFile(
        text: text,
        pack: pack,
        speechRate: speechRate,
        outputWavPath: outWav.path,
      );
      if (!synth.success) {
        return false;
      }

      final played = await DeviceBridge.playWavFile(outWav.path);
      if (!played) {
        _lastError = 'Native WAV playback failed';
        _lastDiagnostic = 'Kokoro synthesized audio, but OS playback failed.';
      }
      return played;
    } catch (e) {
      _lastError = '$e';
      _lastDiagnostic = 'Kokoro error: $e';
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

  /// Stops active playback and marks Kokoro idle (zero CPU/RAM retained).
  Future<void> releaseIdleResources() async {
    await DeviceBridge.stopWavFile();
    _isEngineLoaded = false;
  }

  Future<void> stop() => releaseIdleResources();
}
