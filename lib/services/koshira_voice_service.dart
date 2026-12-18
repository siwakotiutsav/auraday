import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'kokoro_tts_service.dart';
import 'speech_manager.dart';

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

/// Facade over Koshira's centralized [SpeechManager].
/// Ensures every speech request in the app routes through the exact same
/// single-speaker manager with strict voice enforcement (no silent fallback).
class KoshiraVoiceService {
  final SpeechManager manager = SpeechManager();

  KokoroTtsService get kokoro => manager.kokoro;
  bool get isSpeaking => manager.isSpeaking;
  bool get isPaused => manager.isPaused;
  int get queuedCount => manager.queuedCount;
  String get activeVoiceLabel => manager.activeVoiceLabel;
  String get lastUsedEngine => manager.lastUsedEngine;
  String get lastDiagnostic => manager.lastDiagnostic;
  KokoroReadinessState get kokoroReadiness => manager.kokoroReadiness;
  SpeechErrorState? get lastSpeechError => manager.lastError;
  bool get usedFallbackOnLastSpeech => false;

  set onStateChanged(VoidCallback? cb) => manager.onStateChanged = cb;
  set onPlaybackActiveChanged(void Function(bool isPlaying)? cb) =>
      manager.onPlaybackActiveChanged = cb;

  static int scoreVoice({
    required String name,
    required String locale,
    required KoshiraVoiceChoice choice,
  }) =>
      SpeechManager.scoreVoice(name: name, locale: locale, choice: choice);

  static Map<String, String>? pickBestVoice(
    List<Map<String, String>> voices,
    KoshiraVoiceChoice choice,
  ) =>
      SpeechManager.pickBestVoice(voices, choice);

  static String cleanForSpeech(String raw) => SpeechManager.cleanForSpeech(raw);

  /// Detects optional wake phrases such as "Hey Koshira" or a user-customized
  /// assistant name / wake phrase and returns the remaining command.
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

  Future<void> syncPreloadForSettings(
    KoshiraVoiceSettings settings, {
    bool doWarmup = true,
  }) =>
      manager.syncPreloadForSettings(settings, doWarmup: doWarmup);

  Future<void> handleLifecycle({
    required bool isForeground,
    required bool isDetached,
    required KoshiraVoiceSettings settings,
  }) =>
      manager.handleLifecycle(
        isForeground: isForeground,
        isDetached: isDetached,
        settings: settings,
      );

  Future<void> speak(
    String text,
    KoshiraVoiceSettings settings, {
    bool enqueue = false,
    String sourceTag = 'general',
  }) {
    if (enqueue) {
      return manager.enqueue(text, settings, sourceTag: sourceTag);
    }
    return manager.play(text, settings, sourceTag: sourceTag);
  }

  /// Explicit user-triggered voice sample preview (never auto-fired).
  Future<void> preview(KoshiraVoiceSettings settings) {
    final assistant = settings.assistantName.trim().isEmpty
        ? 'Koshira'
        : settings.assistantName.trim();
    return manager.play(
      'Hello, I am $assistant. This is how your selected voice sounds.',
      settings,
      sourceTag: 'preview',
    );
  }

  Future<void> pause() => manager.pause();
  Future<void> resume() => manager.resume();
  Future<void> stop() => manager.stop(clearQueue: true);
  Future<void> cancelAll() => manager.cancelAll();
  Future<void> retryLast({KoshiraVoiceSettings? overrideSettings}) =>
      manager.retryLast(overrideSettings: overrideSettings);
  void clearError() => manager.clearError();
  Future<void> dispose() => manager.dispose();
}
