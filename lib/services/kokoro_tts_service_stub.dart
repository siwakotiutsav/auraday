import '../models/models.dart';

class KokoroTtsService {
  bool get isEngineLoaded => false;

  Future<bool> hasBundledVoiceAsset(KokoroVoicePack pack) async => true;

  Future<bool> speakOffline({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
  }) async =>
      false;

  Future<void> releaseIdleResources() async {}

  Future<void> stop() async {}
}
