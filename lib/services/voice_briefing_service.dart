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
/// Synthesis tier order:
/// 1. Kokoro TTS (Primary — local neural OpenAI-compatible speech endpoint)
/// 2. Piper TTS (Secondary — local offline ONNX CLI)
/// 3. Device Neural Voice (Built-In — auto-selects best matching OS voice for
///    Sita, Rabina, Utsav, or Ram)
class VoiceBriefingService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  VoidCallback? onSpeakingStateChanged;
  bool _isSpeaking = false;
  String _lastEngineUsed = 'Device Neural Voice';
  String _lastSpokenText = '';
  List<Map<String, String>> _availableOsVoices = [];

  bool get isSpeaking => _isSpeaking;
  String get lastEngineUsed => _lastEngineUsed;
  String get lastSpokenText => _lastSpokenText;

  Future<void> _ensureInit() async {
    if (_initialized || isLinuxDesktop) return;
    try {
      await _tts.setLanguage('en-US');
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
      final rawVoices = await _tts.getVoices;
      if (rawVoices is List) {
        _availableOsVoices = rawVoices
            .whereType<Map>()
            .map(
              (m) => {
                'name': (m['name'] ?? '').toString(),
                'locale': (m['locale'] ?? '').toString(),
              },
            )
            .where((v) => v['locale']!.toLowerCase().startsWith('en'))
            .toList();
      }
    } catch (_) {
      // Gracefully continue in headless/test environments.
    }
    _initialized = true;
  }

  /// Strips Markdown syntax so AI assistant responses and briefings sound clean
  /// and natural when read aloud.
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

    // 1. Primary: Kokoro TTS (local/offline OpenAI-compatible endpoint)
    if (settings.preferredEngine == VoiceEnginePreference.kokoro) {
      final ok = await _tryKokoroTts(
        text: cleaned,
        profile: profile,
        settings: settings,
      );
      if (ok) {
        _lastEngineUsed = 'Kokoro Neural TTS (${profile.name})';
        _isSpeaking = false;
        onSpeakingStateChanged?.call();
        return;
      }
    }

    // 2. Secondary: Piper TTS (local offline ONNX CLI)
    if (settings.preferredEngine == VoiceEnginePreference.kokoro ||
        settings.preferredEngine == VoiceEnginePreference.piper) {
      final ok = await _tryPiperTts(
        text: cleaned,
        profile: profile,
        settings: settings,
      );
      if (ok) {
        _lastEngineUsed = 'Piper Offline TTS (${profile.name})';
        _isSpeaking = false;
        onSpeakingStateChanged?.call();
        return;
      }
    }

    // 3. Built-In Device Neural Voice Fallback (Windows/macOS/Android/iOS/Linux/Web)
    _lastEngineUsed = 'Device Neural Voice (${profile.name})';
    if (isLinuxDesktop) {
      await speakWithLinuxFallback(cleaned);
      _isSpeaking = false;
      onSpeakingStateChanged?.call();
      return;
    }

    await _ensureInit();
    try {
      await _selectBestOsVoiceForProfile(profile);
      final normalizedRate =
          ((settings.speed * 0.48) + profile.defaultRateOffset).clamp(0.25, 0.85);
      await _tts.setSpeechRate(normalizedRate);
      await _tts.setVolume(settings.volume.clamp(0.0, 1.0));
      await _tts.setPitch(profile.defaultPitch.clamp(0.75, 1.35));
      await _tts.speak(cleaned);
    } catch (_) {
      _isSpeaking = false;
      onSpeakingStateChanged?.call();
    }
  }

  /// Backwards-compatible helper for Morning Briefing.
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

  Future<void> _selectBestOsVoiceForProfile(AuraVoiceProfile profile) async {
    if (_availableOsVoices.isEmpty) return;
    for (final hint in profile.osVoiceHints) {
      for (final voice in _availableOsVoices) {
        if (voice['name']!.toLowerCase().contains(hint)) {
          await _tts.setVoice({
            'name': voice['name']!,
            'locale': voice['locale']!,
          });
          return;
        }
      }
    }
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
