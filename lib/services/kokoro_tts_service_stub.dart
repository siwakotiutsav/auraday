import 'package:flutter/foundation.dart';
import '../models/models.dart';

class KokoroSynthesisResult {
  final bool success;
  final String? wavPath;
  final int synthesisMs;
  final double durationSec;
  final int sampleRate;
  final bool fromCache;
  final String? error;

  const KokoroSynthesisResult({
    required this.success,
    this.wavPath,
    this.synthesisMs = 0,
    this.durationSec = 0,
    this.sampleRate = 24000,
    this.fromCache = false,
    this.error,
  });
}

class KokoroTtsService {
  VoidCallback? onStateChanged;

  bool get isEngineLoaded => false;
  bool get isPreloading => false;
  bool get isSpeaking => false;
  KokoroReadinessState get readiness => KokoroReadinessState.idle;
  String get lastDiagnostic => 'Kokoro offline voice requires a native build.';
  String? get lastError => 'Unsupported platform';
  int get lastPreloadMs => 0;

  static List<String> splitSentencesForPipelining(String text) => [text.trim()];

  Future<bool> hasBundledVoiceAsset(KokoroVoicePack pack) async => false;

  Future<bool> preload({
    KokoroVoicePack warmupPack = KokoroVoicePack.afHeart,
    bool doWarmup = true,
    String? overrideModelDir,
    String? overrideOrtDllPath,
  }) async =>
      false;

  Future<KokoroSynthesisResult> synthesizeToWavFile({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
    required String outputWavPath,
    bool useCache = true,
    String? overrideModelDir,
    String? overrideOrtDllPath,
  }) async =>
      const KokoroSynthesisResult(
        success: false,
        error: 'Kokoro offline voice requires a native build.',
      );

  Future<({bool completed, bool cancelled, String? error})> speakOffline({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
    bool Function()? isCancelled,
    bool Function()? isPaused,
  }) async =>
      (
        completed: false,
        cancelled: false,
        error: 'Kokoro offline voice requires a native build.',
      );

  Future<void> stopPlayback() async {}
  Future<void> releaseIdleResources() async {}
  Future<void> handleLifecycle({
    required bool isForeground,
    required bool isDetached,
    required bool kokoroSelected,
    KokoroVoicePack activePack = KokoroVoicePack.afHeart,
  }) async {}
  Future<void> stop() async {}
  Future<void> dispose() async {}
}
