import 'dart:typed_data';

Future<String?> getCachedAudioPath(String cacheKey) async => null;
Future<String?> saveCachedAudioBytes(String cacheKey, Uint8List bytes) async =>
    null;
Future<bool> playAudioFile(String filePath, {double volume = 1.0}) async =>
    false;
Future<void> stopAudioFilePlayback() async {}
Future<bool> synthesizeWithPiperCli({
  required String executablePath,
  required String modelPath,
  required String text,
  required String outputWavPath,
  double lengthScale = 1.0,
}) async =>
    false;
Future<String?> captureLocalSpeechToText({int timeoutSeconds = 6}) async =>
    null;
Future<int> clearVoiceAudioCache() async => 0;
Future<int> getVoiceAudioCacheCount() async => 0;
