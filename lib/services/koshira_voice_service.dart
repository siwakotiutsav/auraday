import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/models.dart';
import 'kokoro_tts_service.dart';

class WakePhraseMatch {
  final bool matched;
  final String matchedPhrase;
  final String commandText;

  const WakePhraseMatch({
    required this.matched,
    this.matchedPhrase = '',
    this.commandText = '',
  });
}

/// Clean, simplified 2-voice engine for Koshira:
/// - **Best Female Voice**
/// - **Best Male Voice**
///
/// Automatically ranks available OS voices to pick the highest-quality free
/// neural/enhanced voice (Windows Neural / Siri Enhanced / Google Network
/// Neural / System TTS) without overwhelming users with dozens of options.
class KoshiraVoiceService {
  final FlutterTts _tts = FlutterTts();
  final KokoroTtsService kokoro = KokoroTtsService();
  bool _initialized = false;
  bool _isSpeaking = false;
  String _activeVoiceLabel = 'System Natural Voice';
  String _lastUsedEngine = 'Online Voice (System)';
  List<Map<String, String>> _cachedVoices = [];
  VoidCallback? onStateChanged;

  bool get isSpeaking => _isSpeaking;
  String get activeVoiceLabel => _activeVoiceLabel;
  String get lastUsedEngine => _lastUsedEngine;
  String get lastDiagnostic => kokoro.lastDiagnostic;
  bool get usedFallbackOnLastSpeech =>
      _lastUsedEngine.contains('Auto Fallback');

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

  /// Scores an OS voice map for naturalness + gender match so Koshira always
  /// picks the highest quality free voice available on the user's device.
  static int scoreVoice({
    required String name,
    required String locale,
    required KoshiraVoiceChoice choice,
  }) {
    final n = name.toLowerCase();
    final l = locale.toLowerCase();
    int score = 0;

    // Prefer English locale cleanly
    if (l.startsWith('en-us') || l.startsWith('en_us')) {
      score += 30;
    } else if (l.startsWith('en')) {
      score += 20;
    } else {
      score -= 40;
    }

    // Strongly prioritize neural / natural / enhanced / Siri / network voices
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

    // Gender preference match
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

  /// Picks the single best matching voice map for Best Female or Best Male.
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

  /// Strips Markdown formatting so spoken briefings and plans sound natural.
  static String cleanForSpeech(String raw) {
    return raw
        .replaceAll(RegExp(r'#{1,6}\s*'), '')
        .replaceAll(RegExp(r'\*\*|__|`'), '')
        .replaceAll(RegExp(r'[•▸→]'), ', ')
        .replaceAll(RegExp(r'\n+'), '. ')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  /// Detects optional wake phrases such as "Hey Koshira" or a user-customized
  /// assistant name / wake phrase and returns the remaining productivity command.
  static WakePhraseMatch detectWakePhrase(
    String input,
    KoshiraVoiceSettings settings,
  ) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const WakePhraseMatch(matched: false);
    }
    final candidates = <String>{
      if (settings.wakePhrase.trim().isNotEmpty) settings.wakePhrase.trim(),
      if (settings.assistantName.trim().isNotEmpty) ...[
        'Hey ${settings.assistantName.trim()}',
        settings.assistantName.trim(),
      ],
      'Hey Koshira',
    }.toList()
      ..sort((a, b) => b.length.compareTo(a.length));

    final lower = trimmed.toLowerCase();
    for (final phrase in candidates) {
      final pLower = phrase.toLowerCase();
      if (lower == pLower) {
        return WakePhraseMatch(
          matched: true,
          matchedPhrase: phrase,
          commandText: '',
        );
      }
      if (lower.startsWith(pLower)) {
        final after = trimmed.substring(phrase.length);
        if (after.isEmpty || RegExp(r'^[\s,:.!?-]+').hasMatch(after)) {
          final remaining =
              after.replaceFirst(RegExp(r'^[\s,:.!?-]+'), '').trim();
          return WakePhraseMatch(
            matched: true,
            matchedPhrase: phrase,
            commandText: remaining,
          );
        }
      }
    }
    return WakePhraseMatch(matched: false, commandText: trimmed);
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    try {
      _tts.setStartHandler(() {
        _isSpeaking = true;
        onStateChanged?.call();
      });
      _tts.setCompletionHandler(() {
        _isSpeaking = false;
        onStateChanged?.call();
      });
      _tts.setCancelHandler(() {
        _isSpeaking = false;
        onStateChanged?.call();
      });
      _tts.setErrorHandler((_) {
        _isSpeaking = false;
        onStateChanged?.call();
      });
      await _tts.setLanguage('en-US');
      final raw = await _tts.getVoices;
      if (raw is List) {
        _cachedVoices = raw
            .whereType<Map>()
            .map((m) => {
                  'name': (m['name'] ?? '').toString(),
                  'locale': (m['locale'] ?? '').toString(),
                })
            .where((m) => m['name']!.isNotEmpty)
            .toList();
      }
    } catch (_) {
      // Safe fallback in headless / test environments.
    }
  }

  Future<void> speak(String text, KoshiraVoiceSettings settings) async {
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty) return;

    // 1. Built-in Offline Kokoro TTS (af_heart or am_michael) — loaded lazily
    //    only during speech generation and released immediately when idle.
    final kokoroPack = settings.voiceType.kokoroPack;
    if (kokoroPack != null) {
      _activeVoiceLabel = kokoroPack.displayName;
      _isSpeaking = true;
      onStateChanged?.call();

      final playedOffline = await kokoro.speakOffline(
        text: cleaned,
        pack: kokoroPack,
        speechRate: settings.speechRate,
      );
      if (playedOffline) {
        _lastUsedEngine =
            'Kokoro TTS (${kokoroPack.voiceId}) · 24 kHz Neural';
        _isSpeaking = false;
        onStateChanged?.call();
        return;
      }
      // Automatic fallback to Device/System Voice with honest diagnostic detail
      final reason = kokoro.lastError ?? 'runtime unavailable';
      _lastUsedEngine =
          'Device/System Voice (Auto Fallback from ${kokoroPack.voiceId}: $reason)';
    } else {
      _lastUsedEngine = 'Device/System Voice';
    }

    // 2. Device / System Voice (default, and automatic fallback for Kokoro)
    await _ensureInitialized();
    try {
      await _tts.stop();
      final effectiveChoice = settings.effectiveSystemFallbackChoice;
      await _tts.setSpeechRate(settings.speechRate.clamp(0.35, 0.65));
      await _tts.setPitch(
        effectiveChoice == KoshiraVoiceChoice.bestFemale ? 1.03 : 0.94,
      );
      await _tts.setVolume(1.0);

      final picked = pickBestVoice(_cachedVoices, effectiveChoice);
      if (picked != null) {
        _activeVoiceLabel = picked['name']!;
        await _tts.setVoice(picked);
      } else {
        _activeVoiceLabel = effectiveChoice.label;
      }

      _isSpeaking = true;
      onStateChanged?.call();
      await _tts.speak(cleaned);
    } catch (_) {
      _isSpeaking = false;
      onStateChanged?.call();
    }
  }

  Future<void> preview(KoshiraVoiceSettings settings) {
    final assistant = settings.assistantName.trim().isEmpty
        ? 'Koshira'
        : settings.assistantName.trim();
    return speak(
      'Good morning! I am $assistant, your productivity companion. '
      'Your schedule is clear this morning — ready to start a focused session?',
      settings,
    );
  }

  Future<void> stop() async {
    await kokoro.stop();
    try {
      await _tts.stop();
    } catch (_) {}
    _isSpeaking = false;
    onStateChanged?.call();
  }
}
