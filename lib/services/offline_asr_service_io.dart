import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;
import 'device_bridge.dart';
import 'mic_capture.dart';

class AsrTranscriptionResult {
  final bool success;
  final String text;
  final String? error;

  const AsrTranscriptionResult({
    required this.success,
    this.text = '',
    this.error,
  });
}

void _asrWorkerMain(SendPort mainSendPort) {
  final workerPort = ReceivePort();
  mainSendPort.send(workerPort.sendPort);

  sherpa_onnx.OnlineRecognizer? recognizer;
  sherpa_onnx.OnlineStream? stream;
  bool bindingsInitialized = false;

  void freeAll() {
    try {
      stream?.free();
    } catch (_) {}
    stream = null;
    try {
      recognizer?.free();
    } catch (_) {}
    recognizer = null;
  }

  workerPort.listen((dynamic message) {
    if (message is! Map<String, dynamic>) return;
    final cmd = message['cmd'] as String? ?? '';
    final reply = message['replyPort'] as SendPort?;

    if (cmd == 'init') {
      try {
        freeAll();
        final modelDir = message['modelDir'] as String;
        final numThreads = message['numThreads'] as int? ?? 2;
        final windowsOrtDllPath = message['windowsOrtDllPath'] as String?;

        if (!bindingsInitialized) {
          String? windowsDllDir;
          if (Platform.isWindows) {
            final candidates = <String>[
              if (windowsOrtDllPath != null && windowsOrtDllPath.isNotEmpty)
                windowsOrtDllPath,
              '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}onnxruntime.dll',
            ];
            for (final dll in candidates) {
              final f = File(dll);
              if (f.existsSync()) {
                DynamicLibrary.open(dll);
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
          bindingsInitialized = true;
        }

        final sep = Platform.pathSeparator;
        recognizer = sherpa_onnx.OnlineRecognizer(
          sherpa_onnx.OnlineRecognizerConfig(
            model: sherpa_onnx.OnlineModelConfig(
              transducer: sherpa_onnx.OnlineTransducerModelConfig(
                encoder: '$modelDir${sep}encoder-epoch-99-avg-1.int8.onnx',
                decoder: '$modelDir${sep}decoder-epoch-99-avg-1.int8.onnx',
                joiner: '$modelDir${sep}joiner-epoch-99-avg-1.int8.onnx',
              ),
              tokens: '$modelDir${sep}tokens.txt',
              numThreads: numThreads,
              provider: 'cpu',
              debug: false,
            ),
            enableEndpoint: true,
            rule1MinTrailingSilence: 2.2,
            rule2MinTrailingSilence: 1.1,
            rule3MinUtteranceLength: 16.0,
          ),
        );
        reply?.send({'ok': true});
      } catch (e) {
        freeAll();
        reply?.send({'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'start') {
      try {
        stream?.free();
        stream = recognizer?.createStream();
        reply?.send({'ok': stream != null});
      } catch (e) {
        reply?.send({'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'feed') {
      try {
        if (recognizer == null || stream == null) {
          reply?.send({'text': '', 'endpoint': false});
          return;
        }
        final samples = message['samples'] as Float32List;
        final sampleRate = message['sampleRate'] as int? ?? 16000;
        stream!.acceptWaveform(samples: samples, sampleRate: sampleRate);
        while (recognizer!.isReady(stream!)) {
          recognizer!.decode(stream!);
        }
        final text = recognizer!.getResult(stream!).text.trim();
        final endpoint = recognizer!.isEndpoint(stream!);
        reply?.send({'text': text, 'endpoint': endpoint});
      } catch (e) {
        reply?.send({'text': '', 'endpoint': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'finish') {
      try {
        if (recognizer == null || stream == null) {
          reply?.send({'text': ''});
          return;
        }
        // Flush trailing audio with 0.5s silence
        stream!.acceptWaveform(samples: Float32List(8000), sampleRate: 16000);
        stream!.inputFinished();
        while (recognizer!.isReady(stream!)) {
          recognizer!.decode(stream!);
        }
        final text = recognizer!.getResult(stream!).text.trim();
        stream?.free();
        stream = null;
        reply?.send({'text': text});
      } catch (e) {
        reply?.send({'text': '', 'error': '$e'});
      }
      return;
    }

    if (cmd == 'shutdown') {
      freeAll();
      reply?.send({'ok': true});
      workerPort.close();
      return;
    }
  });
}

/// Dedicated Offline Streaming English Speech Recognition Manager powered by
/// **`sherpa-onnx` (`sherpa-onnx-streaming-zipformer-en-20M-2023-02-17` int8)**.
///
/// Completely separate from Kokoro TTS and requires ZERO Google Speech Services.
/// Delivers real-time partial transcription (~0.03 RTF) and natural endpointing.
class OfflineAsrService {
  static const String encoderAsset =
      'assets/sherpa_asr/encoder-epoch-99-avg-1.int8.onnx';
  static const String decoderAsset =
      'assets/sherpa_asr/decoder-epoch-99-avg-1.int8.onnx';
  static const String joinerAsset =
      'assets/sherpa_asr/joiner-epoch-99-avg-1.int8.onnx';
  static const String tokensAsset = 'assets/sherpa_asr/tokens.txt';

  final MicCaptureService _mic = MicCaptureService();
  Isolate? _worker;
  SendPort? _workerPort;
  bool _ready = false;
  bool _isListening = false;
  bool _stopRequested = false;
  String? _cachedModelDir;
  String _lastDiagnostic = 'Offline Sherpa-ONNX ASR idle';
  StreamSubscription<MicAudioFrame>? _micSub;

  bool get isReady => _ready;
  bool get isListening => _isListening;
  String get lastDiagnostic => _lastDiagnostic;

  /// Normalizes uppercase transducer output into natural readable English and
  /// cleans common phonetic spellings of "Koshira".
  static String normalizeTranscript(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    var text = trimmed.toLowerCase();
    // Normalize common phonetic approximations of "Koshira"
    text = text.replaceAll(
      RegExp(r'\b(qushura|coshira|coshera|kashira|koshura|ko shira)\b'),
      'Koshira',
    );
    text = text.replaceAll(RegExp(r'\bto morrow\b'), 'tomorrow');
    text = text.replaceAll(RegExp(r'\bi\b'), 'I');
    if (text.isNotEmpty) {
      text = text[0].toUpperCase() + text.substring(1);
    }
    return text.trim();
  }

  Future<bool> _extractAssetIfMissing(String assetPath, File target) async {
    if (target.existsSync() && target.lengthSync() > 0) return true;
    try {
      final data = await rootBundle.load(assetPath);
      await target.parent.create(recursive: true);
      final tmp = File('${target.path}.part');
      await tmp.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      if (target.existsSync()) await target.delete();
      await tmp.rename(target.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<({String? dir, String? error})> _prepareModelDir({
    String? overrideModelDir,
  }) async {
    if (overrideModelDir != null && overrideModelDir.isNotEmpty) {
      return (dir: overrideModelDir, error: null);
    }
    if (_cachedModelDir != null &&
        File('$_cachedModelDir${Platform.pathSeparator}tokens.txt')
            .existsSync()) {
      return (dir: _cachedModelDir, error: null);
    }

    final base = await DeviceBridge.getAppCacheDir();
    final sep = Platform.pathSeparator;
    final dirPath = '$base${sep}sherpa_asr_en_20m';

    final required = [
      (encoderAsset, File('$dirPath${sep}encoder-epoch-99-avg-1.int8.onnx'), 'ASR encoder'),
      (decoderAsset, File('$dirPath${sep}decoder-epoch-99-avg-1.int8.onnx'), 'ASR decoder'),
      (joinerAsset, File('$dirPath${sep}joiner-epoch-99-avg-1.int8.onnx'), 'ASR joiner'),
      (tokensAsset, File('$dirPath${sep}tokens.txt'), 'ASR tokens.txt'),
    ];
    for (final item in required) {
      if (!await _extractAssetIfMissing(item.$1, item.$2)) {
        return (dir: null, error: 'Bundled offline ${item.$3} missing.');
      }
    }
    _cachedModelDir = dirPath;
    return (dir: dirPath, error: null);
  }

  Future<Map<String, dynamic>> _send(
    Map<String, dynamic> msg, {
    Duration timeout = const Duration(seconds: 25),
  }) async {
    if (_workerPort == null) {
      final readyPort = ReceivePort();
      _worker = await Isolate.spawn(_asrWorkerMain, readyPort.sendPort);
      _workerPort = await readyPort.first as SendPort;
      readyPort.close();
    }
    final rp = ReceivePort();
    try {
      _workerPort!.send({...msg, 'replyPort': rp.sendPort});
      final res = await rp.first.timeout(timeout);
      return res is Map<String, dynamic> ? res : {'ok': false};
    } finally {
      rp.close();
    }
  }

  Future<bool> initialize({
    String? overrideModelDir,
    String? overrideOrtDllPath,
  }) async {
    if (_ready && _workerPort != null) return true;
    final prep = await _prepareModelDir(overrideModelDir: overrideModelDir);
    if (prep.dir == null) {
      _lastDiagnostic = prep.error ?? 'Offline ASR model missing';
      return false;
    }
    final res = await _send({
      'cmd': 'init',
      'modelDir': prep.dir!,
      'numThreads': Platform.numberOfProcessors.clamp(2, 4),
      'windowsOrtDllPath': overrideOrtDllPath,
    });
    _ready = res['ok'] == true;
    _lastDiagnostic = _ready
        ? 'Offline Sherpa-ONNX Streaming ASR ready'
        : 'Offline ASR init error: ${res['error'] ?? 'unknown'}';
    return _ready;
  }

  /// Captures microphone audio natively (16 kHz mono PCM), streams frames to
  /// offline Sherpa-ONNX ASR with live partial transcript callbacks, and stops
  /// automatically on speech endpoint or manual [stopListening].
  Future<AsrTranscriptionResult> listenAndTranscribe({
    Duration maxDuration = const Duration(seconds: 12),
    void Function(String partial)? onPartial,
    void Function(double level)? onMicLevel,
  }) async {
    if (_isListening) {
      return const AsrTranscriptionResult(
        success: false,
        error: 'Speech recognition is already active.',
      );
    }

    if (!await initialize()) {
      return AsrTranscriptionResult(
        success: false,
        error: _lastDiagnostic,
      );
    }

    final started = await _send({'cmd': 'start'});
    if (started['ok'] != true) {
      return const AsrTranscriptionResult(
        success: false,
        error: 'Could not start offline speech stream.',
      );
    }

    final micStream = await _mic.start(sampleRate: 16000);
    if (micStream == null) {
      return const AsrTranscriptionResult(
        success: false,
        error:
            'Microphone could not be opened. Check microphone permission and audio device.',
      );
    }

    _isListening = true;
    _stopRequested = false;
    final completer = Completer<AsrTranscriptionResult>();
    String latestPartial = '';
    bool feeding = false;
    bool sawSpeech = false;

    final timer = Timer(maxDuration, () {
      _stopRequested = true;
      if (!completer.isCompleted) {
        unawaited(_finishCapture(completer, latestPartial));
      }
    });

    _micSub = micStream.listen(
      (frame) async {
        onMicLevel?.call(frame.rmsLevel);
        if (frame.rmsLevel > 0.015) sawSpeech = true;
        if (_stopRequested || feeding || completer.isCompleted) return;
        feeding = true;
        try {
          final res = await _send({
            'cmd': 'feed',
            'samples': frame.samples,
            'sampleRate': 16000,
          });
          final rawText = (res['text'] as String? ?? '').trim();
          if (rawText.isNotEmpty) {
            sawSpeech = true;
            final nice = normalizeTranscript(rawText);
            if (nice != latestPartial) {
              latestPartial = nice;
              onPartial?.call(nice);
            }
          }
          if (res['endpoint'] == true && sawSpeech && latestPartial.isNotEmpty) {
            _stopRequested = true;
            if (!completer.isCompleted) {
              await _finishCapture(completer, latestPartial);
            }
          }
        } catch (_) {
        } finally {
          feeding = false;
        }
      },
      onError: (Object err) {
        if (!completer.isCompleted) {
          completer.complete(
            AsrTranscriptionResult(success: false, error: '$err'),
          );
        }
      },
    );

    final result = await completer.future;
    timer.cancel();
    await _micSub?.cancel();
    _micSub = null;
    await _mic.stop();
    _isListening = false;
    onMicLevel?.call(0.0);
    return result;
  }

  Future<void> _finishCapture(
    Completer<AsrTranscriptionResult> completer,
    String fallbackPartial,
  ) async {
    try {
      final res = await _send({'cmd': 'finish'});
      final raw = (res['text'] as String? ?? '').trim();
      final finalText =
          normalizeTranscript(raw.isNotEmpty ? raw : fallbackPartial);
      if (!completer.isCompleted) {
        if (finalText.isEmpty) {
          completer.complete(
            const AsrTranscriptionResult(
              success: false,
              error: 'No speech detected. Try speaking closer to the microphone.',
            ),
          );
        } else {
          _lastDiagnostic = 'Transcribed offline: "$finalText"';
          completer.complete(
            AsrTranscriptionResult(success: true, text: finalText),
          );
        }
      }
    } catch (e) {
      if (!completer.isCompleted) {
        completer.complete(
          AsrTranscriptionResult(success: false, error: '$e'),
        );
      }
    }
  }

  Future<void> stopListening() async {
    _stopRequested = true;
    await _micSub?.cancel();
    _micSub = null;
    await _mic.stop();
    _isListening = false;
  }

  Future<void> dispose() async {
    await stopListening();
    if (_workerPort != null) {
      try {
        await _send({'cmd': 'shutdown'}, timeout: const Duration(seconds: 2));
      } catch (_) {}
    }
    _worker?.kill(priority: Isolate.immediate);
    _worker = null;
    _workerPort = null;
    _ready = false;
  }
}
