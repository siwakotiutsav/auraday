import 'dart:async';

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

class OfflineAsrService {
  bool get isReady => false;
  bool get isListening => false;
  String get lastDiagnostic => 'Offline ASR requires a native build.';

  static String normalizeTranscript(String raw) => raw.trim();

  Future<bool> initialize({String? overrideModelDir, String? overrideOrtDllPath}) async =>
      false;

  Future<AsrTranscriptionResult> listenAndTranscribe({
    Duration maxDuration = const Duration(seconds: 12),
    void Function(String partial)? onPartial,
    void Function(double level)? onMicLevel,
  }) async =>
      const AsrTranscriptionResult(
        success: false,
        error: 'Offline speech recognition requires a native build.',
      );

  Future<void> stopListening() async {}
  Future<void> dispose() async {}
}
