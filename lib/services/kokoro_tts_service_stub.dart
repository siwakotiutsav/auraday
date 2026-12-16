import '../models/models.dart';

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

class KokoroTtsService {
  bool get isEngineLoaded => false;
  String get lastDiagnostic => 'Offline Kokoro TTS is not available on web.';
  String? get lastError => 'Unsupported platform';

  Future<bool> hasBundledVoiceAsset(KokoroVoicePack pack) async => true;

  Future<KokoroSynthesisResult> synthesizeToWavFile({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
    required String outputWavPath,
    String? overrideModelDir,
    String? overrideOrtDllPath,
  }) async =>
      const KokoroSynthesisResult(
        success: false,
        error: 'Offline Kokoro TTS is only supported on native platforms.',
      );

  Future<bool> speakOffline({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
  }) async =>
      false;

  Future<void> releaseIdleResources() async {}

  Future<void> stop() async {}
}
