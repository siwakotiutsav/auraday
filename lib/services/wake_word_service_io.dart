import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;
import 'device_bridge.dart';
import 'mic_capture.dart';

/// Greedy longest-match BPE tokenizer over Sherpa-ONNX KWS `tokens.txt` so
/// `"Hey Koshira"` and ANY custom English wake phrase / assistant name can be
/// encoded reliably into valid KWS keyword lines at runtime.
String encodeKwsBpePhrase(String phrase, Set<String> vocab) {
  final words = phrase
      .toUpperCase()
      .replaceAll(RegExp(r"[^A-Z0-9'\s]"), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  final tokens = <String>[];
  for (final w in words) {
    var remaining = '\u2581$w';
    while (remaining.isNotEmpty) {
      String? matched;
      for (int len = remaining.length; len >= 1; len--) {
        final cand = remaining.substring(0, len);
        if (vocab.contains(cand)) {
          matched = cand;
          break;
        }
      }
      if (matched == null) {
        remaining = remaining.substring(1);
      } else {
        tokens.add(matched);
        remaining = remaining.substring(matched.length);
      }
    }
  }
  return tokens.join(' ');
}

void _kwsWorkerMain(SendPort mainSendPort) {
  final workerPort = ReceivePort();
  mainSendPort.send(workerPort.sendPort);

  sherpa_onnx.KeywordSpotter? spotter;
  sherpa_onnx.OnlineStream? stream;
  bool bindingsInitialized = false;

  void freeAll() {
    try {
      stream?.free();
    } catch (_) {}
    stream = null;
    try {
      spotter?.free();
    } catch (_) {}
    spotter = null;
  }

  workerPort.listen((dynamic message) {
    if (message is! Map<String, dynamic>) return;
    final cmd = message['cmd'] as String? ?? '';
    final reply = message['replyPort'] as SendPort?;

    if (cmd == 'init') {
      try {
        freeAll();
        final modelDir = message['modelDir'] as String;
        final keywordsFilePath = message['keywordsFilePath'] as String;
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
        spotter = sherpa_onnx.KeywordSpotter(
          sherpa_onnx.KeywordSpotterConfig(
            model: sherpa_onnx.OnlineModelConfig(
              transducer: sherpa_onnx.OnlineTransducerModelConfig(
                encoder:
                    '$modelDir${sep}encoder-epoch-12-avg-2-chunk-16-left-64.int8.onnx',
                decoder:
                    '$modelDir${sep}decoder-epoch-12-avg-2-chunk-16-left-64.int8.onnx',
                joiner:
                    '$modelDir${sep}joiner-epoch-12-avg-2-chunk-16-left-64.int8.onnx',
              ),
              tokens: '$modelDir${sep}tokens.txt',
              numThreads: 2,
              provider: 'cpu',
              debug: false,
            ),
            keywordsFile: keywordsFilePath,
            keywordsScore: 2.0,
            keywordsThreshold: 0.15,
          ),
        );
        stream = spotter!.createStream();
        reply?.send({'ok': true});
      } catch (e) {
        freeAll();
        reply?.send({'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'feed') {
      try {
        if (spotter == null || stream == null) {
          reply?.send({'keyword': ''});
          return;
        }
        final samples = message['samples'] as Float32List;
        stream!.acceptWaveform(samples: samples, sampleRate: 16000);
        while (spotter!.isReady(stream!)) {
          spotter!.decode(stream!);
        }
        final kw = spotter!.getResult(stream!).keyword.trim();
        if (kw.isNotEmpty) {
          spotter!.reset(stream!);
        }
        reply?.send({'keyword': kw});
      } catch (_) {
        reply?.send({'keyword': ''});
      }
      return;
    }

    if (cmd == 'reset') {
      try {
        if (spotter != null && stream != null) {
          spotter!.reset(stream!);
        }
      } catch (_) {}
      reply?.send({'ok': true});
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

/// Dedicated ultra-lightweight (~5.2 MB) offline Keyword Spotting (KWS) engine
/// using **`sherpa-onnx-kws-zipformer-gigaspeech-3.3M-2024-01-01` (int8)**.
///
/// - Never runs full ASR continuously — wakes full ASR only after spotting the wake phrase.
/// - Supports `"Hey Koshira"` + custom assistant names / wake phrases.
/// - Includes built-in **echo/playback suppression** (`setSuppressed`) so
///   Koshira's own voice never triggers the wake-word detector.
class WakeWordService {
  static const String encoderAsset =
      'assets/sherpa_kws/encoder-epoch-12-avg-2-chunk-16-left-64.int8.onnx';
  static const String decoderAsset =
      'assets/sherpa_kws/decoder-epoch-12-avg-2-chunk-16-left-64.int8.onnx';
  static const String joinerAsset =
      'assets/sherpa_kws/joiner-epoch-12-avg-2-chunk-16-left-64.int8.onnx';
  static const String tokensAsset = 'assets/sherpa_kws/tokens.txt';

  final MicCaptureService _mic = MicCaptureService();
  Isolate? _worker;
  SendPort? _workerPort;
  StreamSubscription<MicAudioFrame>? _micSub;
  bool _isActive = false;
  bool _isSuppressed = false;
  bool _feeding = false;
  DateTime _lastTriggerAt = DateTime.fromMillisecondsSinceEpoch(0);
  String? _cachedModelDir;
  String _statusLabel = 'Wake word inactive';

  bool get isActive => _isActive;
  bool get isSuppressed => _isSuppressed;
  String get statusLabel => _statusLabel;

  /// Suppresses microphone frame processing while Koshira is speaking or
  /// while full ASR is actively recording a command, preventing self-triggering.
  void setSuppressed(bool suppressed) {
    _isSuppressed = suppressed;
    if (!suppressed && _workerPort != null) {
      // Clear any residual echo state right as playback ends
      unawaited(_send({'cmd': 'reset'}).catchError((_) => <String, dynamic>{}));
    }
  }

  /// Generates valid KWS `keywords.txt` lines (no spaces in `@Label`!) for
  /// `"Hey Koshira"` plus phonetic variants and any custom assistant/wake phrase.
  static String buildKeywordsFileContent({
    required String wakePhrase,
    required String assistantName,
    required Set<String> vocab,
  }) {
    final cleanWake =
        wakePhrase.trim().isEmpty ? 'Hey Koshira' : wakePhrase.trim();
    final cleanName =
        assistantName.trim().isEmpty ? 'Koshira' : assistantName.trim();
    final label = cleanWake.replaceAll(RegExp(r'\s+'), '_');

    final phrases = <String>{cleanWake};
    if (cleanWake.toLowerCase().contains('koshira') ||
        cleanName.toLowerCase() == 'koshira') {
      phrases.addAll(const [
        'Hey Koshira',
        'Hey Coshera',
        'Hey Kashira',
        'Hey Coshira',
        'Hey Qushura',
      ]);
    } else {
      phrases.add('Hey $cleanName');
    }

    final lines = <String>[];
    for (final p in phrases) {
      final encoded = encodeKwsBpePhrase(p, vocab);
      if (encoded.isNotEmpty) {
        lines.add('$encoded @$label');
      }
    }
    return '${lines.join('\n')}\n';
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
    final dirPath = '$base${sep}sherpa_kws_en_3m';

    final required = [
      (
        encoderAsset,
        File('$dirPath${sep}encoder-epoch-12-avg-2-chunk-16-left-64.int8.onnx'),
        'KWS encoder',
      ),
      (
        decoderAsset,
        File('$dirPath${sep}decoder-epoch-12-avg-2-chunk-16-left-64.int8.onnx'),
        'KWS decoder',
      ),
      (
        joinerAsset,
        File('$dirPath${sep}joiner-epoch-12-avg-2-chunk-16-left-64.int8.onnx'),
        'KWS joiner',
      ),
      (tokensAsset, File('$dirPath${sep}tokens.txt'), 'KWS tokens.txt'),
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
    Duration timeout = const Duration(seconds: 20),
  }) async {
    if (_workerPort == null) {
      final rp = ReceivePort();
      _worker = await Isolate.spawn(_kwsWorkerMain, rp.sendPort);
      _workerPort = await rp.first as SendPort;
      rp.close();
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

  Future<bool> start({
    required String wakePhrase,
    required String assistantName,
    required void Function(String keyword) onDetected,
    void Function(double level)? onMicLevel,
    void Function(String error)? onError,
    String? overrideModelDir,
    String? overrideOrtDllPath,
  }) async {
    await stop();
    final prep = await _prepareModelDir(overrideModelDir: overrideModelDir);
    if (prep.dir == null) {
      _statusLabel = prep.error ?? 'Offline wake-word model missing';
      onError?.call(_statusLabel);
      return false;
    }

    final sep = Platform.pathSeparator;
    final dir = prep.dir!;
    final vocab = File('$dir${sep}tokens.txt')
        .readAsLinesSync()
        .map((l) => l.split(' ').first)
        .where((t) => t.isNotEmpty)
        .toSet();
    final kwContent = buildKeywordsFileContent(
      wakePhrase: wakePhrase,
      assistantName: assistantName,
      vocab: vocab,
    );
    final kwFile = File('$dir${sep}active_keywords.txt')
      ..writeAsStringSync(kwContent);

    final initRes = await _send({
      'cmd': 'init',
      'modelDir': dir,
      'keywordsFilePath': kwFile.path,
      'windowsOrtDllPath': overrideOrtDllPath,
    });
    if (initRes['ok'] != true) {
      _statusLabel = 'Wake-word init error: ${initRes['error'] ?? 'unknown'}';
      onError?.call(_statusLabel);
      return false;
    }

    final micStream = await _mic.start(sampleRate: 16000);
    if (micStream == null) {
      _statusLabel =
          'Microphone unavailable for wake-word detection. Use Push-to-Talk.';
      onError?.call(_statusLabel);
      return false;
    }

    _isActive = true;
    _statusLabel = 'Listening offline for "$wakePhrase"';

    _micSub = micStream.listen(
      (frame) async {
        if (_isSuppressed || !_isActive) {
          onMicLevel?.call(0.0);
          return;
        }
        onMicLevel?.call(frame.rmsLevel);
        if (_feeding) return;
        _feeding = true;
        try {
          final res = await _send({
            'cmd': 'feed',
            'samples': frame.samples,
          });
          final kw = (res['keyword'] as String? ?? '').trim();
          if (kw.isNotEmpty && !_isSuppressed) {
            final now = DateTime.now();
            if (now.difference(_lastTriggerAt) > const Duration(seconds: 2)) {
              _lastTriggerAt = now;
              onDetected(kw.replaceAll('_', ' '));
            }
          }
        } catch (_) {
        } finally {
          _feeding = false;
        }
      },
      onError: (Object err) {
        _statusLabel = 'Wake-word mic error: $err';
        onError?.call(_statusLabel);
      },
    );
    return true;
  }

  Future<void> stop() async {
    _isActive = false;
    _statusLabel = 'Wake word inactive';
    await _micSub?.cancel();
    _micSub = null;
    await _mic.stop();
  }

  Future<void> dispose() async {
    await stop();
    if (_workerPort != null) {
      try {
        await _send({'cmd': 'shutdown'}, timeout: const Duration(seconds: 2));
      } catch (_) {}
    }
    _worker?.kill(priority: Isolate.immediate);
    _worker = null;
    _workerPort = null;
  }
}
