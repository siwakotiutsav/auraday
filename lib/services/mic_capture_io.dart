import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

class MicAudioFrame {
  final Float32List samples;
  final double rmsLevel;

  const MicAudioFrame({required this.samples, required this.rmsLevel});
}

final class _WaveFormatEx extends Struct {
  @Uint16()
  external int wFormatTag;
  @Uint16()
  external int nChannels;
  @Uint32()
  external int nSamplesPerSec;
  @Uint32()
  external int nAvgBytesPerSec;
  @Uint16()
  external int nBlockAlign;
  @Uint16()
  external int wBitsPerSample;
  @Uint16()
  external int cbSize;
}

final class _WaveHdr extends Struct {
  external Pointer<Uint8> lpData;
  @Uint32()
  external int dwBufferLength;
  @Uint32()
  external int dwBytesRecorded;
  @IntPtr()
  external int dwUser;
  @Uint32()
  external int dwFlags;
  @Uint32()
  external int dwLoops;
  external Pointer<Void> lpNext;
  @IntPtr()
  external int reserved;
}

typedef _WaveInOpenNative = Uint32 Function(
  Pointer<IntPtr> phwi,
  Uint32 uDeviceID,
  Pointer<_WaveFormatEx> pwfx,
  IntPtr dwCallback,
  IntPtr dwInstance,
  Uint32 fdwOpen,
);
typedef _WaveInOpenDart = int Function(
  Pointer<IntPtr> phwi,
  int uDeviceID,
  Pointer<_WaveFormatEx> pwfx,
  int dwCallback,
  int dwInstance,
  int fdwOpen,
);

typedef _WaveInHdrOpNative = Uint32 Function(
  IntPtr hwi,
  Pointer<_WaveHdr> pwh,
  Uint32 cbwh,
);
typedef _WaveInHdrOpDart = int Function(
  int hwi,
  Pointer<_WaveHdr> pwh,
  int cbwh,
);

typedef _WaveInSimpleNative = Uint32 Function(IntPtr hwi);
typedef _WaveInSimpleDart = int Function(int hwi);

const int _waveFormatPcm = 1;
const int _waveMapper = 0xFFFFFFFF;
const int _whdrDone = 0x00000001;

/// Background isolate capturing 16 kHz 16-bit mono PCM natively via Win32
/// `winmm.dll` (`waveInOpen` / `waveInAddBuffer`) on Windows x64 & ARM64.
void _windowsMicIsolateMain(List<Object> args) {
  final sendPort = args[0] as SendPort;
  final sampleRate = args[1] as int;
  final controlPort = ReceivePort();
  sendPort.send(controlPort.sendPort);

  bool stopped = false;
  controlPort.listen((msg) {
    if (msg == 'stop') {
      stopped = true;
    }
  });

  final winmm = DynamicLibrary.open('winmm.dll');
  final waveInOpen =
      winmm.lookupFunction<_WaveInOpenNative, _WaveInOpenDart>('waveInOpen');
  final waveInPrepareHeader =
      winmm.lookupFunction<_WaveInHdrOpNative, _WaveInHdrOpDart>(
    'waveInPrepareHeader',
  );
  final waveInUnprepareHeader =
      winmm.lookupFunction<_WaveInHdrOpNative, _WaveInHdrOpDart>(
    'waveInUnprepareHeader',
  );
  final waveInAddBuffer =
      winmm.lookupFunction<_WaveInHdrOpNative, _WaveInHdrOpDart>(
    'waveInAddBuffer',
  );
  final waveInStart =
      winmm.lookupFunction<_WaveInSimpleNative, _WaveInSimpleDart>(
    'waveInStart',
  );
  final waveInStop =
      winmm.lookupFunction<_WaveInSimpleNative, _WaveInSimpleDart>(
    'waveInStop',
  );
  final waveInReset =
      winmm.lookupFunction<_WaveInSimpleNative, _WaveInSimpleDart>(
    'waveInReset',
  );
  final waveInClose =
      winmm.lookupFunction<_WaveInSimpleNative, _WaveInSimpleDart>(
    'waveInClose',
  );

  final phwi = calloc<IntPtr>();
  final fmt = calloc<_WaveFormatEx>();
  fmt.ref.wFormatTag = _waveFormatPcm;
  fmt.ref.nChannels = 1;
  fmt.ref.nSamplesPerSec = sampleRate;
  fmt.ref.wBitsPerSample = 16;
  fmt.ref.nBlockAlign = 2;
  fmt.ref.nAvgBytesPerSec = sampleRate * 2;
  fmt.ref.cbSize = 0;

  final openRes = waveInOpen(phwi, _waveMapper, fmt, 0, 0, 0);
  if (openRes != 0) {
    calloc.free(fmt);
    calloc.free(phwi);
    sendPort.send({'error': 'Windows waveInOpen failed (code $openRes)'});
    controlPort.close();
    return;
  }

  final hwi = phwi.value;
  const numBuffers = 4;
  final bufBytes = (sampleRate ~/ 10) * 2; // 100 ms chunks = 3200 bytes
  final headers = <Pointer<_WaveHdr>>[];
  final dataPtrs = <Pointer<Uint8>>[];

  try {
    for (int i = 0; i < numBuffers; i++) {
      final data = calloc<Uint8>(bufBytes);
      final hdr = calloc<_WaveHdr>();
      hdr.ref.lpData = data;
      hdr.ref.dwBufferLength = bufBytes;
      hdr.ref.dwFlags = 0;
      waveInPrepareHeader(hwi, hdr, sizeOf<_WaveHdr>());
      waveInAddBuffer(hwi, hdr, sizeOf<_WaveHdr>());
      headers.add(hdr);
      dataPtrs.add(data);
    }

    waveInStart(hwi);

    Future<void> pollLoop() async {
      while (!stopped) {
        bool hadData = false;
        for (int i = 0; i < numBuffers; i++) {
          final hdr = headers[i];
          if ((hdr.ref.dwFlags & _whdrDone) != 0) {
            hadData = true;
            final recorded = hdr.ref.dwBytesRecorded;
            if (recorded > 0 && !stopped) {
              final bytes = Uint8List.fromList(
                hdr.ref.lpData.asTypedList(recorded),
              );
              sendPort.send(bytes);
            }
            if (!stopped) {
              hdr.ref.dwFlags &= ~_whdrDone;
              waveInAddBuffer(hwi, hdr, sizeOf<_WaveHdr>());
            }
          }
        }
        await Future<void>.delayed(
          Duration(milliseconds: hadData ? 10 : 25),
        );
      }

      try {
        waveInStop(hwi);
        waveInReset(hwi);
      } catch (_) {}
      for (int i = 0; i < headers.length; i++) {
        try {
          waveInUnprepareHeader(hwi, headers[i], sizeOf<_WaveHdr>());
        } catch (_) {}
        calloc.free(headers[i]);
        calloc.free(dataPtrs[i]);
      }
      try {
        waveInClose(hwi);
      } catch (_) {}
      calloc.free(fmt);
      calloc.free(phwi);
      controlPort.close();
    }

    unawaited(pollLoop());
  } catch (e) {
    try {
      waveInClose(hwi);
    } catch (_) {}
    calloc.free(fmt);
    calloc.free(phwi);
    sendPort.send({'error': '$e'});
    controlPort.close();
  }
}

/// Cross-platform 16 kHz mono PCM microphone capture service:
/// - **Windows (x64 & ARM64):** Native Win32 `winmm.dll` (`waveIn*` via FFI)
/// - **Android:** Native `AudioRecord` (`VOICE_RECOGNITION` + AEC) EventChannel
/// - **iOS:** Native `AVAudioEngine` 16 kHz PCM EventChannel
/// - **Linux / macOS:** `parec` / `arecord` / `rec` stdout PCM stream
class MicCaptureService {
  static const EventChannel _nativeMicChannel =
      EventChannel('com.koshira.app/mic_stream');

  StreamController<MicAudioFrame>? _controller;
  StreamSubscription<dynamic>? _nativeSub;
  Isolate? _winIsolate;
  ReceivePort? _winRecvPort;
  SendPort? _winCtrlPort;
  Process? _unixProc;
  bool _isCapturing = false;

  bool get isCapturing => _isCapturing;
  bool get isSupported =>
      Platform.isWindows ||
      Platform.isAndroid ||
      Platform.isIOS ||
      Platform.isLinux ||
      Platform.isMacOS;

  static MicAudioFrame pcm16BytesToFrame(Uint8List bytes) {
    final sampleCount = bytes.length ~/ 2;
    final floats = Float32List(sampleCount);
    final bd = ByteData.sublistView(bytes);
    double sumSq = 0;
    for (int i = 0; i < sampleCount; i++) {
      final s = bd.getInt16(i * 2, Endian.little) / 32768.0;
      floats[i] = s;
      sumSq += s * s;
    }
    final rms = sampleCount > 0 ? math.sqrt(sumSq / sampleCount) : 0.0;
    return MicAudioFrame(samples: floats, rmsLevel: rms.clamp(0.0, 1.0));
  }

  Future<Stream<MicAudioFrame>?> start({int sampleRate = 16000}) async {
    await stop();
    _controller = StreamController<MicAudioFrame>.broadcast();
    _isCapturing = true;

    try {
      if (Platform.isAndroid || Platform.isIOS) {
        _nativeSub = _nativeMicChannel.receiveBroadcastStream().listen(
          (dynamic event) {
            if (event is Uint8List && event.length >= 2) {
              _controller?.add(pcm16BytesToFrame(event));
            }
          },
          onError: (Object err) {
            _controller?.addError(err);
          },
        );
        return _controller!.stream;
      }

      if (Platform.isWindows) {
        _winRecvPort = ReceivePort();
        final ready = Completer<bool>();
        _winRecvPort!.listen((dynamic msg) {
          if (msg is SendPort) {
            _winCtrlPort = msg;
            if (!ready.isCompleted) ready.complete(true);
          } else if (msg is Uint8List && msg.length >= 2) {
            _controller?.add(pcm16BytesToFrame(msg));
          } else if (msg is Map && msg['error'] != null) {
            if (!ready.isCompleted) ready.complete(false);
            _controller?.addError(StateError('${msg['error']}'));
          }
        });
        _winIsolate = await Isolate.spawn(
          _windowsMicIsolateMain,
          [_winRecvPort!.sendPort, sampleRate],
        );
        final ok = await ready.future.timeout(
          const Duration(seconds: 3),
          onTimeout: () => false,
        );
        if (!ok) {
          await stop();
          return null;
        }
        return _controller!.stream;
      }

      if (Platform.isLinux || Platform.isMacOS) {
        final candidates = Platform.isMacOS
            ? [
                ('rec', ['-q', '-r', '$sampleRate', '-c', '1', '-b', '16', '-e', 'signed-integer', '-t', 'raw', '-']),
              ]
            : [
                ('parec', ['--format=s16le', '--rate=$sampleRate', '--channels=1']),
                ('arecord', ['-q', '-f', 'S16_LE', '-r', '$sampleRate', '-c', '1', '-t', 'raw']),
              ];
        for (final c in candidates) {
          try {
            _unixProc = await Process.start(c.$1, c.$2);
            _unixProc!.stdout.listen((chunk) {
              if (chunk.length >= 2) {
                _controller?.add(pcm16BytesToFrame(Uint8List.fromList(chunk)));
              }
            });
            return _controller!.stream;
          } catch (_) {}
        }
      }
    } catch (_) {}

    await stop();
    return null;
  }

  Future<void> stop() async {
    _isCapturing = false;
    await _nativeSub?.cancel();
    _nativeSub = null;

    if (_winCtrlPort != null) {
      try {
        _winCtrlPort!.send('stop');
      } catch (_) {}
      _winCtrlPort = null;
    }
    _winRecvPort?.close();
    _winRecvPort = null;
    if (_winIsolate != null) {
      final iso = _winIsolate!;
      _winIsolate = null;
      Future<void>.delayed(const Duration(milliseconds: 200), () {
        iso.kill(priority: Isolate.immediate);
      });
    }

    _unixProc?.kill();
    _unixProc = null;

    await _controller?.close();
    _controller = null;
  }
}
