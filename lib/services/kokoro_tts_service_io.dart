import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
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

/// On-demand Offline Natural AI Voice Pack manager powered by **Kokoro TTS**.
///
/// Key guarantees:
/// - **Zero base app size impact**: Kokoro ONNX engine (`model_quantized.onnx`)
///   and voice pack are NEVER bundled in the base app installer.
/// - **Single-voice storage**: Installs ONLY ONE selected voice (`af_heart` OR
///   `am_michael`). Switching voices deletes the previously installed voice pack
///   before downloading the new one — both voices are never kept together.
/// - **Safe automatic fallback**: If offline synthesis fails or the device lacks
///   a local Kokoro ONNX runner, `speakOffline` returns `false` so
///   `KoshiraVoiceService` seamlessly falls back to the OS/system voice.
class KokoroTtsService {
  static const String modelUrl =
      'https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX/resolve/main/onnx/model_quantized.onnx';
  static const String modelFileName = 'kokoro-v1.0-quantized.onnx';

  Process? _activePlayback;

  Directory _kokoroDir() {
    String base;
    if (Platform.isWindows) {
      base = Platform.environment['LOCALAPPDATA'] ?? Directory.systemTemp.path;
    } else if (Platform.isMacOS) {
      final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
      base = '$home/Library/Application Support';
    } else if (Platform.isLinux) {
      final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
      base = '$home/.local/share';
    } else {
      base = Directory.systemTemp.path;
    }
    return Directory('$base${Platform.pathSeparator}Koshira${Platform.pathSeparator}kokoro');
  }

  File _modelFile() =>
      File('${_kokoroDir().path}${Platform.pathSeparator}$modelFileName');

  File _voiceFile(KokoroVoicePack pack) => File(
        '${_kokoroDir().path}${Platform.pathSeparator}voices${Platform.pathSeparator}${pack.voiceFileName}',
      );

  File _manifestFile() =>
      File('${_kokoroDir().path}${Platform.pathSeparator}manifest.json');

  Future<bool> isEngineInstalled() async {
    final model = _modelFile();
    return model.existsSync() && model.lengthSync() > 0;
  }

  /// Detects which single Kokoro voice pack (if any) is currently installed.
  Future<KokoroVoicePack?> detectInstalledVoice() async {
    try {
      final manifest = _manifestFile();
      if (manifest.existsSync()) {
        final data =
            jsonDecode(await manifest.readAsString()) as Map<String, dynamic>;
        final id = data['voiceId'] as String?;
        for (final pack in KokoroVoicePack.values) {
          if (pack.voiceId == id && _voiceFile(pack).existsSync()) {
            return pack;
          }
        }
      }
      for (final pack in KokoroVoicePack.values) {
        if (_voiceFile(pack).existsSync()) return pack;
      }
    } catch (_) {}
    return null;
  }

  /// Installs the Kokoro TTS engine (if not yet present) and **ONLY ONE**
  /// selected voice pack (`af_heart` or `am_michael`). Any other previously
  /// installed Kokoro voice pack is removed automatically so both voices are
  /// never downloaded or stored simultaneously.
  Future<KokoroInstallResult> installSingleVoicePack(
    KokoroVoicePack pack, {
    KokoroProgressCallback? onProgress,
    bool simulateForTesting = false,
  }) async {
    try {
      final dir = _kokoroDir();
      final voicesDir = Directory('${dir.path}${Platform.pathSeparator}voices');
      if (!voicesDir.existsSync()) {
        await voicesDir.create(recursive: true);
      }

      // Enforce single-voice rule: remove any OTHER voice pack first!
      for (final other in KokoroVoicePack.values) {
        if (other != pack) {
          final otherFile = _voiceFile(other);
          if (otherFile.existsSync()) {
            await otherFile.delete();
          }
        }
      }

      if (simulateForTesting) {
        onProgress?.call(0.5, 'Installing Kokoro engine...');
        await _modelFile().writeAsString('kokoro-engine-placeholder');
        onProgress?.call(0.9, 'Installing ${pack.voiceId} voice pack...');
        await _voiceFile(pack).writeAsString('kokoro-voice-${pack.voiceId}');
        await _writeManifest(pack);
        onProgress?.call(1.0, 'Ready: ${pack.displayName}');
        return KokoroInstallResult(
          success: true,
          installedVoice: pack,
          message: 'Installed Kokoro TTS with ${pack.displayName}.',
        );
      }

      // Step 1: Download ONLY the selected single voice pack (~520 KB)
      onProgress?.call(0.05, 'Downloading ${pack.voiceId} voice pack...');
      final voiceOk = await _streamDownload(
        url: pack.voiceDownloadUrl,
        destination: _voiceFile(pack),
        onChunkProgress: (p) => onProgress?.call(
          0.05 + p * 0.20,
          'Downloading ${pack.voiceId} (${(p * 100).round()}%)...',
        ),
      );
      if (!voiceOk) {
        return KokoroInstallResult(
          success: false,
          message:
              'Could not download ${pack.voiceId}. Check your internet connection — Koshira will continue using your system voice.',
        );
      }

      // Step 2: Download Kokoro ONNX engine ONLY if not already installed
      final model = _modelFile();
      if (!model.existsSync() || model.lengthSync() < 1024 * 1024) {
        onProgress?.call(0.26, 'Installing Kokoro TTS engine (one-time)...');
        final engineOk = await _streamDownload(
          url: modelUrl,
          destination: model,
          onChunkProgress: (p) => onProgress?.call(
            0.26 + p * 0.70,
            'Installing Kokoro engine (${(p * 100).round()}%)...',
          ),
        );
        if (!engineOk) {
          return const KokoroInstallResult(
            success: false,
            message:
                'Kokoro engine download interrupted. Please retry when online — system voice remains active.',
          );
        }
      }

      await _writeManifest(pack);
      onProgress?.call(1.0, 'Installed ${pack.displayName}');
      return KokoroInstallResult(
        success: true,
        installedVoice: pack,
        message: 'Kokoro Offline Natural Voice (${pack.voiceId}) is ready!',
      );
    } catch (e) {
      return KokoroInstallResult(
        success: false,
        message: 'Offline voice install failed: $e',
      );
    }
  }

  Future<void> _writeManifest(KokoroVoicePack pack) async {
    await _manifestFile().writeAsString(
      jsonEncode({
        'engine': 'kokoro-onnx-v1.0',
        'modelFile': modelFileName,
        'voiceId': pack.voiceId,
        'voiceFile': pack.voiceFileName,
        'installedAt': DateTime.now().toIso8601String(),
      }),
    );
  }

  Future<bool> _streamDownload({
    required String url,
    required File destination,
    void Function(double progress)? onChunkProgress,
  }) async {
    final client = http.Client();
    IOSink? sink;
    final tmp = File('${destination.path}.part');
    try {
      final req = http.Request('GET', Uri.parse(url));
      final resp = await client.send(req).timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) return false;

      final total = resp.contentLength ?? 0;
      int received = 0;
      sink = tmp.openWrite();
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          onChunkProgress?.call((received / total).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (destination.existsSync()) {
        await destination.delete();
      }
      await tmp.rename(destination.path);
      return true;
    } catch (_) {
      try {
        await sink?.close();
        if (tmp.existsSync()) await tmp.delete();
      } catch (_) {}
      return false;
    } finally {
      client.close();
    }
  }

  /// Removes the Kokoro engine and installed voice pack cleanly to reclaim storage.
  Future<void> uninstallAll() async {
    await stop();
    try {
      final dir = _kokoroDir();
      if (dir.existsSync()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  /// Attempts local Kokoro TTS synthesis & native audio playback.
  /// Returns `true` if spoken via Kokoro; returns `false` on any error or when
  /// a local ONNX audio runner is unavailable so the caller immediately falls
  /// back to the system voice.
  Future<bool> speakOffline({
    required String text,
    required KokoroVoicePack pack,
    required double speechRate,
  }) async {
    final model = _modelFile();
    final voice = _voiceFile(pack);
    if (!model.existsSync() || !voice.existsSync()) {
      return false;
    }

    try {
      final outWav = File(
        '${_kokoroDir().path}${Platform.pathSeparator}last_speech.wav',
      );
      if (outWav.existsSync()) {
        await outWav.delete();
      }

      // Convert flutter_tts rate (0.35..0.65) -> Kokoro speed (0.75..1.35)
      final speed = (speechRate * 2.08).clamp(0.75, 1.35).toStringAsFixed(2);

      // Try local `kokoro-tts` CLI if installed alongside the Kokoro voice pack.
      final synth = await Process.run(
        'kokoro-tts',
        [
          '--model',
          model.path,
          '--voices',
          voice.path,
          '--voice',
          pack.voiceId,
          '--speed',
          speed,
          '--output',
          outWav.path,
          text,
        ],
      ).timeout(const Duration(seconds: 12));

      if (synth.exitCode != 0 || !outWav.existsSync() || outWav.lengthSync() < 44) {
        return false;
      }

      return await _playWavFile(outWav.path);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _playWavFile(String wavPath) async {
    await stop();
    try {
      if (Platform.isWindows) {
        final escaped = wavPath.replaceAll("'", "''");
        _activePlayback = await Process.start('powershell.exe', [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          "(New-Object Media.SoundPlayer '$escaped').PlaySync()",
        ]);
      } else if (Platform.isMacOS) {
        _activePlayback = await Process.start('afplay', [wavPath]);
      } else if (Platform.isLinux) {
        _activePlayback = await Process.start('aplay', [wavPath]);
      } else {
        return false;
      }
      final code = await _activePlayback!.exitCode;
      _activePlayback = null;
      return code == 0;
    } catch (_) {
      _activePlayback = null;
      return false;
    }
  }

  Future<void> stop() async {
    try {
      _activePlayback?.kill();
    } catch (_) {}
    _activePlayback = null;
  }
}
