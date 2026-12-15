import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../models/models.dart';
import 'platform_audio_player.dart';
import 'platform_tts_fallback.dart';

/// Unified Assistant Voice Engine used across ALL AuraDay features:
/// Morning Briefings, AI Responses, Calendar Announcements, Meeting Reminders,
/// Task Reminders, Habit Reminders, Weather Summaries, and Notification Readouts.
///
/// Native-First Synthesis Priority (Zero Extra Downloads Required):
///   Primary: Operating System's Highest-Quality Native Voice
///     - Android: Google Speech Services / Gemini-integrated voices
///     - iOS & macOS: Apple Siri voices (Enhanced / Premium)
///     - Windows: Windows Neural Voices / Windows Speech Platform
///     - Linux: System TTS (speech-dispatcher / espeak-ng)
///   Optional Fallback (ONLY if no suitable native system voice exists):
///     1. Kokoro TTS
///     2. Piper TTS
class VoiceBriefingService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  VoidCallback? onSpeakingStateChanged;
  bool _isSpeaking = false;
  String _lastEngineUsed = nativePlatformPriorityLabel();
  String _lastSpokenText = '';
  List<DetectedSystemVoice> _detectedVoices = [];

  bool get isSpeaking => _isSpeaking;
  String get lastEngineUsed => _lastEngineUsed;
  String get lastSpokenText => _lastSpokenText;
  List<DetectedSystemVoice> get detectedNativeVoices =>
      List.unmodifiable(_detectedVoices);

  static String nativePlatformPriorityLabel([TargetPlatform? platform]) {
    if (kIsWeb && platform == null) return 'Browser Native Speech';
    final p = platform ?? defaultTargetPlatform;
    return switch (p) {
      TargetPlatform.android => 'Android Google Speech / Gemini Voices',
      TargetPlatform.iOS => 'iOS Siri Voices',
      TargetPlatform.macOS => 'macOS Siri Voices',
      TargetPlatform.windows => 'Windows Neural / Speech Platform',
      TargetPlatform.linux => 'Linux System TTS',
      TargetPlatform.fuchsia => 'System Native TTS',
    };
  }

  /// Ranks an OS-reported voice name according to platform-specific premium
  /// voice priorities (Google/Gemini on Android, Siri on iOS/macOS,
  /// Windows Neural/Speech Platform on Windows, System TTS on Linux).
  static DetectedSystemVoice classifyNativeVoice({
    required String name,
    required String locale,
    TargetPlatform? platform,
  }) {
    final p = platform ?? defaultTargetPlatform;
    final lower = name.toLowerCase();

    switch (p) {
      case TargetPlatform.android:
        if (lower.contains('gemini') ||
            lower.contains('studio') ||
            lower.contains('wavenet') ||
            lower.contains('neural') ||
            lower.contains('network')) {
          return DetectedSystemVoice(
            name: name,
            locale: locale,
            qualityScore: 98,
            isPremium: true,
            tierLabel: 'Google / Gemini Neural',
          );
        }
        if (lower.contains('google') || lower.contains('en-us-x-')) {
          return DetectedSystemVoice(
            name: name,
            locale: locale,
            qualityScore: 86,
            isPremium: true,
            tierLabel: 'Google Speech Services',
          );
        }
        return DetectedSystemVoice(
          name: name,
          locale: locale,
          qualityScore: 60,
          isPremium: false,
          tierLabel: 'Android System Voice',
        );

      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        if (lower.contains('siri') ||
            lower.contains('premium') ||
            lower.contains('enhanced')) {
          return DetectedSystemVoice(
            name: name,
            locale: locale,
            qualityScore: 98,
            isPremium: true,
            tierLabel: 'Apple Siri Premium',
          );
        }
        if (lower.contains('ava') ||
            lower.contains('zoe') ||
            lower.contains('samantha') ||
            lower.contains('daniel') ||
            lower.contains('alex') ||
            lower.contains('aaron') ||
            lower.contains('nicky')) {
          return DetectedSystemVoice(
            name: name,
            locale: locale,
            qualityScore: 88,
            isPremium: true,
            tierLabel: 'Apple Siri / Enhanced',
          );
        }
        return DetectedSystemVoice(
          name: name,
          locale: locale,
          qualityScore: 64,
          isPremium: false,
          tierLabel: 'Apple System Voice',
        );

      case TargetPlatform.windows:
        if (lower.contains('natural') ||
            lower.contains('neural') ||
            lower.contains('online') ||
            lower.contains('aria') ||
            lower.contains('jenny') ||
            lower.contains('guy') ||
            lower.contains('davis') ||
            lower.contains('sonia') ||
            lower.contains('andrew') ||
            lower.contains('emma')) {
          return DetectedSystemVoice(
            name: name,
            locale: locale,
            qualityScore: 98,
            isPremium: true,
            tierLabel: 'Windows Neural Voice',
          );
        }
        if (lower.contains('microsoft') ||
            lower.contains('zira') ||
            lower.contains('david') ||
            lower.contains('mark')) {
          return DetectedSystemVoice(
            name: name,
            locale: locale,
            qualityScore: 78,
            isPremium: true,
            tierLabel: 'Windows Speech Platform',
          );
        }
        return DetectedSystemVoice(
          name: name,
          locale: locale,
          qualityScore: 60,
          isPremium: false,
          tierLabel: 'Windows System Voice',
        );

      case TargetPlatform.linux:
        return DetectedSystemVoice(
          name: name,
          locale: locale,
          qualityScore: 80,
          isPremium: false,
          tierLabel: 'Linux System TTS',
        );

      case TargetPlatform.fuchsia:
        return DetectedSystemVoice(
          name: name,
          locale: locale,
          qualityScore: 65,
          isPremium: false,
          tierLabel: 'System Voice',
        );
    }
  }

  /// Selects the highest-quality native voice matching [profile] from a list of
  /// detected OS voices.
  static DetectedSystemVoice? pickBestNativeVoice({
    required List<DetectedSystemVoice> voices,
    required AuraVoiceProfile profile,
    String explicitVoiceName = '',
  }) {
    if (voices.isEmpty) return null;
    if (explicitVoiceName.trim().isNotEmpty) {
      for (final v in voices) {
        if (v.name == explicitVoiceName.trim()) return v;
      }
    }

    final sorted = List<DetectedSystemVoice>.from(voices)
      ..sort((a, b) => b.qualityScore.compareTo(a.qualityScore));

    // Prefer highest-quality voice matching one of the profile's hints
    for (final hint in profile.osVoiceHints) {
      for (final v in sorted) {
        if (v.name.toLowerCase().contains(hint)) {
          return v;
        }
      }
    }
    return sorted.first;
  }

  Future<List<DetectedSystemVoice>> discoverNativeVoices() async {
    await _ensureInit(forceRefreshVoices: true);
    return detectedNativeVoices;
  }

  Future<void> _ensureInit({bool forceRefreshVoices = false}) async {
    if (isLinuxDesktop) {
      if (_detectedVoices.isEmpty) {
        _detectedVoices = const [
          DetectedSystemVoice(
            name: 'System Speech Dispatcher (spd-say)',
            locale: 'en-US',
            qualityScore: 82,
            isPremium: true,
            tierLabel: 'Linux System TTS',
          ),
        ];
      }
      _initialized = true;
      return;
    }

    if (_initialized && !forceRefreshVoices) return;
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _tts.setEngine('com.google.android.tts');
        } catch (_) {}
      }
      await _tts.setLanguage('en-US');
      if (!_initialized) {
        _tts.setStartHandler(() {
          _isSpeaking = true;
          onSpeakingStateChanged?.call();
        });
        _tts.setCompletionHandler(() {
          _isSpeaking = false;
          onSpeakingStateChanged?.call();
        });
        _tts.setCancelHandler(() {
          _isSpeaking = false;
          onSpeakingStateChanged?.call();
        });
        _tts.setErrorHandler((_) {
          _isSpeaking = false;
          onSpeakingStateChanged?.call();
        });
      }

      final rawVoices = await _tts.getVoices;
      if (rawVoices is List) {
        final discovered = <DetectedSystemVoice>[];
        for (final entry in rawVoices) {
          if (entry is! Map) continue;
          final name = (entry['name'] ?? '').toString();
          final locale = (entry['locale'] ?? '').toString();
          if (name.isEmpty || !locale.toLowerCase().startsWith('en')) continue;
          discovered.add(classifyNativeVoice(name: name, locale: locale));
        }
        discovered.sort((a, b) => b.qualityScore.compareTo(a.qualityScore));
        _detectedVoices = discovered;
      }
    } catch (_) {
      // Gracefully continue in headless/test environments.
    }
    _initialized = true;
  }

  static String sanitizeForSpeech(String raw) {
    return raw
        .replaceAll(RegExp(r'```[\s\S]*?```'), ' code block omitted ')
        .replaceAll(RegExp(r'[#*_`~>]'), ' ')
        .replaceAll('•', '. ')
        .replaceAll('·', ', ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String computeCacheKey({
    required String engine,
    required String profileId,
    required double speed,
    required String text,
  }) {
    final payload = '$engine|$profileId|${speed.toStringAsFixed(2)}|$text';
    return sha256.convert(utf8.encode(payload)).toString().substring(0, 24);
  }

  String buildBriefingScript({
    required MorningBriefingConfig config,
    required WeatherData weather,
    required bool useFahrenheit,
    required List<CalendarEvent> todayEvents,
    required List<TodoItem> todayTodos,
    DateTime? now,
  }) {
    final dt = now ?? DateTime.now();
    final dayLabel = DateFormat('EEEE, MMMM d').format(dt);
    final greetingPeriod = dt.hour < 12
        ? 'Good morning'
        : dt.hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final namePart = config.greetingName.trim().isEmpty
        ? ''
        : ', ${config.greetingName.trim()}';

    final buffer = StringBuffer();
    buffer.write('$greetingPeriod$namePart! Today is $dayLabel. ');

    if (config.includeWeather) {
      final unit = useFahrenheit ? 'degrees Fahrenheit' : 'degrees Celsius';
      final temp = weather.displayTemp(useFahrenheit).round();
      final high = weather.displayHigh(useFahrenheit).round();
      final low = weather.displayLow(useFahrenheit).round();
      buffer.write(
        'In ${weather.city}, it is currently $temp $unit with ${weather.condition.toLowerCase()}, '
        'a high of $high, and a low of $low. ',
      );
      if (config.includeWeatherTip) {
        buffer.write('${weather.weatherAwareTip} ');
      }
    }

    if (config.includeCalendar) {
      final sorted = List<CalendarEvent>.from(todayEvents)
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      if (sorted.isEmpty) {
        buffer.write('Your Outlook and Google calendars are clear today. ');
      } else {
        final first = sorted.first;
        final timeStr = first.isAllDay
            ? 'all day'
            : DateFormat('h:mm a').format(first.startTime);
        buffer.write(
          'You have ${sorted.length} ${sorted.length == 1 ? 'event' : 'events'} '
          'across Outlook and Google Calendar today. '
          'First up is ${first.title} at $timeStr from ${first.source.label}. ',
        );
      }
    }

    if (config.includeTodos) {
      final pending = todayTodos.where((t) => !t.isCompleted).toList();
      if (pending.isEmpty) {
        buffer.write('All of your to-dos for today are already checked off! ');
      } else {
        final top = pending.take(4).map((t) => t.title).join(', ');
        buffer.write(
          'You have ${pending.length} ${pending.length == 1 ? 'task' : 'tasks'} '
          'on your to-do list for today, including: $top. ',
        );
      }
    }

    buffer.write('Wishing you a calm, focused, and productive day!');
    return buffer.toString();
  }

  /// Unified speech entry point used across the entire app.
  /// Prioritizes the OS's highest-quality native voice first (zero downloads),
  /// respecting system voice & accessibility settings, and falls back to
  /// Kokoro TTS -> Piper TTS only if native platform voices are unavailable.
  Future<void> speakUnified({
    required String text,
    required VoiceSystemSettings settings,
    AuraVoiceProfile? overrideProfile,
  }) async {
    final cleaned = sanitizeForSpeech(text);
    if (cleaned.isEmpty) return;

    await stop();
    final profile = overrideProfile ?? settings.activeProfile;
    _lastSpokenText = cleaned;
    _isSpeaking = true;
    onSpeakingStateChanged?.call();

    // If user explicitly chose an optional fallback engine, try it first
    if (settings.preferredEngine == VoiceEnginePreference.kokoroFallback) {
      if (await _tryKokoroTts(text: cleaned, profile: profile, settings: settings)) {
        _lastEngineUsed = 'Kokoro Fallback TTS (${profile.name})';
        _isSpeaking = false;
        onSpeakingStateChanged?.call();
        return;
      }
    } else if (settings.preferredEngine == VoiceEnginePreference.piperFallback) {
      if (await _tryPiperTts(text: cleaned, profile: profile, settings: settings)) {
        _lastEngineUsed = 'Piper Fallback TTS (${profile.name})';
        _isSpeaking = false;
        onSpeakingStateChanged?.call();
        return;
      }
    }

    // PRIMARY (Default): Highest-Quality Native Operating System Voice
    final nativeOk = await _tryNativeSystemVoice(
      text: cleaned,
      profile: profile,
      settings: settings,
    );
    if (nativeOk) return;

    // OPTIONAL FALLBACK (only when no suitable native system voice exists):
    // 1. Kokoro TTS -> 2. Piper TTS
    if (settings.enableFallbackEngines) {
      if (await _tryKokoroTts(text: cleaned, profile: profile, settings: settings)) {
        _lastEngineUsed = 'Kokoro Fallback TTS (${profile.name})';
        _isSpeaking = false;
        onSpeakingStateChanged?.call();
        return;
      }
      if (await _tryPiperTts(text: cleaned, profile: profile, settings: settings)) {
        _lastEngineUsed = 'Piper Fallback TTS (${profile.name})';
        _isSpeaking = false;
        onSpeakingStateChanged?.call();
        return;
      }
    }

    _isSpeaking = false;
    onSpeakingStateChanged?.call();
  }

  Future<bool> _tryNativeSystemVoice({
    required String text,
    required AuraVoiceProfile profile,
    required VoiceSystemSettings settings,
  }) async {
    if (isLinuxDesktop) {
      final ok = await speakWithLinuxFallback(text);
      if (ok) {
        _lastEngineUsed = 'Linux System TTS (${profile.name})';
        _isSpeaking = false;
        onSpeakingStateChanged?.call();
      }
      return ok;
    }

    await _ensureInit();
    try {
      // Respect the user's configured OS voice unless they chose a specific voice
      // or a distinct profile voice was detected as a premium OS voice.
      final chosen = pickBestNativeVoice(
        voices: _detectedVoices,
        profile: profile,
        explicitVoiceName: settings.preferredOsVoiceName,
      );

      if (chosen != null &&
          (!settings.useUserSystemVoice ||
              settings.preferredOsVoiceName.isNotEmpty ||
              chosen.isPremium)) {
        await _tts.setVoice({'name': chosen.name, 'locale': chosen.locale});
        _lastEngineUsed = '${chosen.tierLabel} (${chosen.name})';
      } else {
        _lastEngineUsed =
            '${nativePlatformPriorityLabel()} (System Default · ${profile.name})';
      }

      // Respect OS accessibility speech settings when enabled
      if (!settings.respectAccessibilitySettings ||
          (settings.speed - 1.0).abs() > 0.02) {
        final rate = ((settings.speed * 0.48) +
                (settings.respectAccessibilitySettings
                    ? 0.0
                    : profile.defaultRateOffset))
            .clamp(0.25, 0.85);
        await _tts.setSpeechRate(rate);
      }

      await _tts.setVolume(settings.volume.clamp(0.0, 1.0));
      await _tts.setPitch(
        settings.respectAccessibilitySettings
            ? 1.0
            : profile.defaultPitch.clamp(0.8, 1.25),
      );

      final result = await _tts.speak(text);
      return result == 1 || result == null;
    } catch (_) {
      return false;
    }
  }

  Future<void> speak({
    required String script,
    required MorningBriefingConfig config,
    VoiceSystemSettings? voiceSettings,
  }) {
    final effective = voiceSettings ??
        VoiceSystemSettings(speed: (config.voiceSpeed * 2.0).clamp(0.5, 1.75));
    return speakUnified(text: script, settings: effective);
  }

  Future<bool> _tryKokoroTts({
    required String text,
    required AuraVoiceProfile profile,
    required VoiceSystemSettings settings,
  }) async {
    final endpoint = settings.kokoroEndpoint.trim();
    if (endpoint.isEmpty) return false;
    final cacheKey = computeCacheKey(
      engine: 'kokoro',
      profileId: profile.id,
      speed: settings.speed,
      text: text,
    );

    if (settings.enableCaching) {
      final cachedPath = await getCachedAudioPath(cacheKey);
      if (cachedPath != null) {
        return playAudioFile(cachedPath, volume: settings.volume);
      }
    }

    try {
      final base = endpoint.replaceAll(RegExp(r'/$'), '');
      final resp = await http
          .post(
            Uri.parse('$base/v1/audio/speech'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'model': 'kokoro',
              'input': text,
              'voice': profile.kokoroVoiceId,
              'response_format': 'wav',
              'speed': settings.speed.clamp(0.5, 1.75),
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (resp.statusCode != 200 || resp.bodyBytes.length <= 44) return false;
      final saved = await saveCachedAudioBytes(cacheKey, resp.bodyBytes);
      if (saved == null) return false;
      return await playAudioFile(saved, volume: settings.volume);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _tryPiperTts({
    required String text,
    required AuraVoiceProfile profile,
    required VoiceSystemSettings settings,
  }) async {
    if (settings.piperModelsDir.trim().isEmpty) return false;
    final cacheKey = computeCacheKey(
      engine: 'piper',
      profileId: profile.id,
      speed: settings.speed,
      text: text,
    );

    if (settings.enableCaching) {
      final cachedPath = await getCachedAudioPath(cacheKey);
      if (cachedPath != null) {
        return playAudioFile(cachedPath, volume: settings.volume);
      }
    }

    final modelFile =
        '${settings.piperModelsDir.trim()}/${profile.piperModelName}.onnx';
    final targetPath = await saveCachedAudioBytes(cacheKey, Uint8List(48));
    if (targetPath == null) return false;

    final ok = await synthesizeWithPiperCli(
      executablePath: settings.piperExecutablePath,
      modelPath: modelFile,
      text: text,
      outputWavPath: targetPath,
      lengthScale: (1.0 / settings.speed).clamp(0.5, 2.0),
    );
    if (!ok) return false;
    return playAudioFile(targetPath, volume: settings.volume);
  }

  Future<void> stop() async {
    await stopAudioFilePlayback();
    if (isLinuxDesktop) {
      await stopLinuxFallback();
    } else {
      try {
        await _tts.stop();
      } catch (_) {}
    }
    _isSpeaking = false;
    onSpeakingStateChanged?.call();
  }
}
