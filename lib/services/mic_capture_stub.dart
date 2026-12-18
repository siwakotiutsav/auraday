import 'dart:async';
import 'dart:typed_data';

class MicAudioFrame {
  final Float32List samples;
  final double rmsLevel;

  const MicAudioFrame({required this.samples, required this.rmsLevel});
}

class MicCaptureService {
  bool get isCapturing => false;
  bool get isSupported => false;

  Future<Stream<MicAudioFrame>?> start({int sampleRate = 16000}) async => null;
  Future<void> stop() async {}
}
