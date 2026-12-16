import '../models/models.dart';

typedef KokoroProgressCallback = void Function(double progress, String status);

class KokoroInstallResult {
  final bool success;
  final KokoroVoicePack? installedVoice;
  final String message;

  const KokoroInstallResult({
    required this.success,
    this.installedVoice,
    required this.message,
  });
}

class KokoroTtsService {
  static const String modelUrl =
      'https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX/resolve/main/onnx/model_quantized.onnx';

  Future<KokoroVoicePack?> detectInstalledVoice() async => null;

  Future<bool> isEngineInstalled() async => false;

  Future<KokoroInstallResult> installSingleVoicePack(
    KokoroVoicePack pack, {
    KokoroProgressCallback? onProgress,
    bool simulateForTesting = false,
  }) async {
    onProgress?.call(1.0, 'Installed ${pack.displayName}');
    return KokoroInstallResult(
      success: true,
      installedVoice: pack,
      message: 'Installed Kokoro TTS (${pack.voiceId}).',
    );
  }

  Future<void> uninstallAll() async {}

  Future<bool> speakOffline({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
  }) async =>
      false;

  Future<void> stop() async {}
}
