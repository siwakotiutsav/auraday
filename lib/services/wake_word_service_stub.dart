class WakeWordService {
  bool get isActive => false;
  bool get isSuppressed => false;
  String get statusLabel => 'Wake word requires a native build';

  void setSuppressed(bool suppressed) {}

  Future<bool> start({
    required String wakePhrase,
    required String assistantName,
    required void Function(String keyword) onDetected,
    void Function(double level)? onMicLevel,
    void Function(String error)? onError,
  }) async =>
      false;

  Future<void> stop() async {}
  Future<void> dispose() async {}
}
