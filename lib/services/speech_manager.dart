import 'dart:async';
import 'dart:collection';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/models.dart';
import 'kokoro_tts_service.dart';

class SpeechRequest {
  final String text;
  final KoshiraVoiceSettings settings;
  final String sourceTag;

  const SpeechRequest({
    required this.text,
    required this.settings,
    this.sourceTag = 'general',
  });
}

/// Centralized single-speaker speech manager for all of Koshira.
///
/// Guarantees:
/// - **Strictly one voice output at a time** (serialized queue + generation lock).
/// - **Zero unexpected device fallback**: when Kokoro (`af_heart` or `am_michael`)
///   is selected, ONLY Kokoro is invoked — `FlutterTts` is NEVER called.
/// - **Zero unnecessary Kokoro initialization**: when Device Voice is selected,
///   Kokoro is never loaded.
/// - **Full playback controls**: `play` (interrupt), `enqueue`, `pause`,
///   `resume`, `stop`, `cancelAll`, `retryLast`.
/// - **Echo/mic suppression callback**: notifies wake-word / ASR capture while
///   speech is active so Koshira never triggers its own wake word.
class SpeechManager {
  final FlutterTts _deviceTts = FlutterTts();
  final KokoroTtsService kokoro = KokoroTtsService();

  final Queue<SpeechRequest> _queue = Queue<SpeechRequest>();
  bool _deviceTtsInitialized = false;
  bool _isProcessing = false;
  bool _isSpeaking = false;
  bool _isPaused = false;
  int _generation = 0;

  String _activeVoiceLabel = 'Device Voice';
  String _lastUsedEngine = 'Device Voice';
  List<Map<String, String>> _cachedDeviceVoices = [];
  SpeechErrorState? _lastError;
  SpeechRequest? _lastRequest;
  Completer<void>? _deviceSpeechCompleter;

  VoidCallback? onStateChanged;
  void Function(bool isPlaying)? onPlaybackActiveChanged;

  SpeechManager() {
    kokoro.onStateChanged = () => onStateChanged?.call();
  }

  bool get isSpeaking => _isSpeaking;
  bool get isPaused => _isPaused;
  int get queuedCount => _queue.length;
  String get activeVoiceLabel => _activeVoiceLabel;
  String get lastUsedEngine => _lastUsedEngine;
  SpeechErrorState? get lastError => _lastError;
  KokoroReadinessState get kokoroReadiness => kokoro.readiness;
  String get lastDiagnostic => kokoro.lastDiagnostic;

  static const _femaleNames = [
    'aria',
    'jenny',
    'ava',
    'emma',
    'sara',
    'samantha',
    'zoe',
    'allison',
    'victoria',
    'karen',
    'moira',
    'tessa',
    'siri',
    'zira',
    'hazel',
    'susan',
    'tpf',
    'sfg',
    'female',
  ];

  static const _maleNames = [
    'guy',
    'andrew',
    'brian',
    'davis',
    'steffan',
    'christopher',
    'daniel',
    'aaron',
    'evan',
    'alex',
    'nathan',
    'arthur',
    'oliver',
    'david',
    'george',
    'mark',
    'tpd',
    'iol',
    'male',
  ];

  static int scoreVoice({
    required String name,
    required String locale,
    required KoshiraVoiceChoice choice,
  }) {
    final n = name.toLowerCase();
    final l = locale.toLowerCase();
    int score = 0;

    if (l.startsWith('en-us') || l.startsWith('en_us')) {
      score += 30;
    } else if (l.startsWith('en')) {
      score += 20;
    } else {
      score -= 40;
    }

    if (n.contains('neural') || n.contains('natural') || n.contains('online')) {
      score += 80;
    }
    if (n.contains('premium') || n.contains('enhanced') || n.contains('siri')) {
      score += 75;
    }
    if (n.contains('gemini') || n.contains('wavenet') || n.contains('network')) {
      score += 70;
    }
    if (n.contains('compact') || n.contains('espeak') || n.contains('eloquence')) {
      score -= 25;
    }

    final targetList =
        choice == KoshiraVoiceChoice.bestFemale ? _femaleNames : _maleNames;
    final otherList =
        choice == KoshiraVoiceChoice.bestFemale ? _maleNames : _femaleNames;

    if (targetList.any((kw) => n.contains(kw))) {
      score += 60;
    } else if (otherList.any((kw) => n.contains(kw))) {
      score -= 50;
    }
    return score;
  }

  static Map<String, String>? pickBestVoice(
    List<Map<String, String>> voices,
    KoshiraVoiceChoice choice,
  ) {
    if (voices.isEmpty) return null;
    Map<String, String>? best;
    int bestScore = -9999;
    for (final v in voices) {
      final s = scoreVoice(
        name: v['name'] ?? '',
        locale: v['locale'] ?? '',
        choice: choice,
      );
      if (s > bestScore) {
        bestScore = s;
        best = v;
      }
    }
    return best;
  }

  static String cleanForSpeech(String raw) {
    return raw
        .replaceAll(RegExp(r'#{1,6}\s*'), '')
        .replaceAll(RegExp(r'\*\*|__|`'), '')
        .replaceAll(RegExp(r'[•▸→]'), ', ')
        .replaceAll(RegExp(r'\n+'), '. ')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  void clearError() {
    if (_lastError != null) {
      _lastError = null;
      onStateChanged?.call();
    }
  }

  /// Synchronizes Kokoro preloading with the user's selected voice type:
  /// - If Kokoro Female/Male is selected: asynchronously preloads + warms up.
  /// - If Device Voice is selected: releases Kokoro if previously loaded (never initializes).
  Future<void> syncPreloadForSettings(
    KoshiraVoiceSettings settings, {
    bool doWarmup = true,
  }) async {
    final pack = settings.voiceType.kokoroPack;
    if (pack == null) {
      if (kokoro.isEngineLoaded || kokoro.isPreloading) {
        await kokoro.releaseIdleResources();
      }
      return;
    }
    await kokoro.preload(warmupPack: pack, doWarmup: doWarmup);
  }

  Future<void> handleLifecycle({
    required bool isForeground,
    required bool isDetached,
    required KoshiraVoiceSettings settings,
  }) {
    return kokoro.handleLifecycle(
      isForeground: isForeground,
      isDetached: isDetached,
      kokoroSelected: settings.voiceType.isKokoroOffline,
      activePack: settings.voiceType.kokoroPack ?? KokoroVoicePack.afHeart,
    );
  }

  Future<void> _ensureDeviceTtsInitialized() async {
    if (_deviceTtsInitialized) return;
    _deviceTtsInitialized = true;
    try {
      _deviceTts.setStartHandler(() {
        _isSpeaking = true;
        onStateChanged?.call();
      });
      _deviceTts.setCompletionHandler(() {
        if (_deviceSpeechCompleter != null &&
            !_deviceSpeechCompleter!.isCompleted) {
          _deviceSpeechCompleter!.complete();
        }
      });
      _deviceTts.setCancelHandler(() {
        if (_deviceSpeechCompleter != null &&
            !_deviceSpeechCompleter!.isCompleted) {
          _deviceSpeechCompleter!.complete();
        }
      });
      _deviceTts.setErrorHandler((_) {
        if (_deviceSpeechCompleter != null &&
            !_deviceSpeechCompleter!.isCompleted) {
          _deviceSpeechCompleter!.complete();
        }
      });
      await _deviceTts.setLanguage('en-US');
      final raw = await _deviceTts.getVoices;
      if (raw is List) {
        _cachedDeviceVoices = raw
            .whereType<Map>()
            .map((m) => {
                  'name': (m['name'] ?? '').toString(),
                  'locale': (m['locale'] ?? '').toString(),
                })
            .where((m) => m['name']!.isNotEmpty)
            .toList();
      }
    } catch (_) {
      // Headless / test environment safe fallback.
    }
  }

  /// Interrupts any active speech, clears pending items, and immediately plays [text].
  Future<void> play(
    String text,
    KoshiraVoiceSettings settings, {
    String sourceTag = 'direct',
  }) async {
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty) return;

    await cancelAll();
    _queue.add(
      SpeechRequest(text: cleaned, settings: settings, sourceTag: sourceTag),
    );
    await _drainQueue();
  }

  /// Interrupts current speech immediately and plays [text] next.
  Future<void> interrupt(
    String text,
    KoshiraVoiceSettings settings, {
    String sourceTag = 'interrupt',
  }) =>
      play(text, settings, sourceTag: sourceTag);

  /// Enqueues [text] so multiple sequential announcements never overlap or race.
  Future<void> enqueue(
    String text,
    KoshiraVoiceSettings settings, {
    String sourceTag = 'queued',
  }) async {
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty) return;

    // Deduplicate identical consecutive requests
    if (_queue.isNotEmpty && _queue.last.text == cleaned) return;
    _queue.add(
      SpeechRequest(text: cleaned, settings: settings, sourceTag: sourceTag),
    );
    onStateChanged?.call();
    if (!_isProcessing) {
      await _drainQueue();
    }
  }

  Future<void> pause() async {
    if (!_isSpeaking || _isPaused) return;
    _isPaused = true;
    try {
      await _deviceTts.pause();
    } catch (_) {}
    onStateChanged?.call();
  }

  Future<void> resume() async {
    if (!_isPaused) return;
    _isPaused = false;
    onStateChanged?.call();
  }

  /// Stops the currently speaking utterance (advancing or clearing queue if [clearQueue]).
  Future<void> stop({bool clearQueue = true}) async {
    _generation++;
    _isPaused = false;
    if (clearQueue) {
      _queue.clear();
    }
    if (_deviceSpeechCompleter != null && !_deviceSpeechCompleter!.isCompleted) {
      _deviceSpeechCompleter!.complete();
    }
    await kokoro.stopPlayback();
    try {
      await _deviceTts.stop();
    } catch (_) {}
    if (_isSpeaking) {
      _isSpeaking = false;
      onPlaybackActiveChanged?.call(false);
    }
    onStateChanged?.call();
  }

  Future<void> cancelAll() => stop(clearQueue: true);

  /// Retries the most recent failed speech request with [overrideSettings] (optional).
  Future<void> retryLast({KoshiraVoiceSettings? overrideSettings}) async {
    final prev = _lastRequest;
    if (prev == null) return;
    clearError();
    await play(
      prev.text,
      overrideSettings ?? prev.settings,
      sourceTag: prev.sourceTag,
    );
  }

  Future<void> _drainQueue() async {
    if (_isProcessing) return;
    _isProcessing = true;

    try {
      while (_queue.isNotEmpty) {
        final req = _queue.removeFirst();
        _lastRequest = req;
        final myGen = ++_generation;
        _lastError = null;
        _isPaused = false;

        // Notify wake-word / mic capture BEFORE audio begins so echo cannot trigger wake word
        _isSpeaking = true;
        onPlaybackActiveChanged?.call(true);
        onStateChanged?.call();

        final kokoroPack = req.settings.voiceType.kokoroPack;
        if (kokoroPack != null) {
          // STRICT RULE: When Kokoro is selected, ONLY Kokoro may speak.
          // NEVER invoke Device TTS silently.
          await _speakWithKokoroOnly(req, kokoroPack, myGen);
        } else {
          // STRICT RULE: When Device Voice is selected, ONLY Device TTS speaks.
          // NEVER initialize Kokoro.
          await _speakWithDeviceVoiceOnly(req, myGen);
        }

        if (_generation == myGen) {
          _isSpeaking = false;
          onPlaybackActiveChanged?.call(false);
          onStateChanged?.call();
        }
      }
    } finally {
      _isProcessing = false;
      if (_isSpeaking) {
        _isSpeaking = false;
        onPlaybackActiveChanged?.call(false);
        onStateChanged?.call();
      }
    }
  }

  Future<void> _speakWithKokoroOnly(
    SpeechRequest req,
    KokoroVoicePack pack,
    int myGen,
  ) async {
    _activeVoiceLabel = pack.displayName;
    onStateChanged?.call();

    // Ensure Device TTS is completely silent before Kokoro speaks
    try {
      await _deviceTts.stop();
    } catch (_) {}

    final result = await kokoro.speakOffline(
      text: req.text,
      pack: pack,
      speechRate: req.settings.speechRate,
      isCancelled: () => _generation != myGen,
      isPaused: () => _isPaused,
    );

    // If this speech request was intentionally cancelled/interrupted, exit cleanly!
    // Never treat cancellation as a failure or trigger any fallback voice.
    if (result.cancelled || _generation != myGen) {
      return;
    }

    if (result.completed) {
      _lastError = null;
      _lastUsedEngine = 'Kokoro TTS (${pack.voiceId}) · 24 kHz Neural';
      return;
    }

    // Kokoro genuinely failed: surface explicit error with Retry / Switch options —
    // DO NOT silently speak with Device Voice!
    final reason = result.error ?? kokoro.lastError ?? 'Kokoro engine unavailable';
    _lastUsedEngine = 'Kokoro TTS (${pack.voiceId}) · Error';
    _lastError = SpeechErrorState(
      message: 'Kokoro (${pack.voiceId}) could not play: $reason',
      failedText: req.text,
      voiceType: req.settings.voiceType,
      occurredAt: DateTime.now(),
    );
    onStateChanged?.call();
  }

  Future<void> _speakWithDeviceVoiceOnly(
    SpeechRequest req,
    int myGen,
  ) async {
    _lastUsedEngine = 'Device Voice';
    await _ensureDeviceTtsInitialized();
    if (_generation != myGen) return;

    try {
      await _deviceTts.stop();
      final choice = req.settings.voiceChoice;
      await _deviceTts.setSpeechRate(req.settings.speechRate.clamp(0.35, 0.65));
      await _deviceTts.setPitch(
        choice == KoshiraVoiceChoice.bestFemale ? 1.03 : 0.94,
      );
      await _deviceTts.setVolume(1.0);

      final picked = pickBestVoice(_cachedDeviceVoices, choice);
      if (picked != null) {
        _activeVoiceLabel = picked['name']!;
        await _deviceTts.setVoice(picked);
      } else {
        _activeVoiceLabel = choice.label;
      }

      if (_generation != myGen) return;

      _deviceSpeechCompleter = Completer<void>();
      final speakResult = await _deviceTts.speak(req.text);
      // In Flutter test / headless harnesses flutter_tts may not fire completion callbacks
      if (speakResult != null && _deviceSpeechCompleter != null) {
        await _deviceSpeechCompleter!.future.timeout(
          Duration(seconds: (req.text.length ~/ 10).clamp(4, 90)),
          onTimeout: () {},
        );
      }
    } on MissingPluginException {
      // Headless / test environment without native TTS channel — no user-facing error.
    } catch (e) {
      if (_generation == myGen) {
        _lastError = SpeechErrorState(
          message: 'Device Voice playback error: $e',
          failedText: req.text,
          voiceType: KoshiraVoiceType.deviceSystem,
          occurredAt: DateTime.now(),
        );
      }
    } finally {
      _deviceSpeechCompleter = null;
    }
  }

  Future<void> dispose() async {
    await cancelAll();
    await kokoro.dispose();
  }
}
