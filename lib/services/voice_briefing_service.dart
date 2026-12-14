import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import 'platform_tts_fallback.dart';

class VoiceBriefingService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  VoidCallback? onSpeakingStateChanged;
  bool _isSpeaking = false;

  bool get isSpeaking => _isSpeaking;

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
    } catch (_) {
      // Gracefully continue if TTS backend is unavailable in headless/test mode.
    }
    _initialized = true;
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

  Future<void> speak({
    required String script,
    required MorningBriefingConfig config,
  }) async {
    await stop();
    _isSpeaking = true;
    onSpeakingStateChanged?.call();

    if (isLinuxDesktop) {
      await speakWithLinuxFallback(script);
      _isSpeaking = false;
      onSpeakingStateChanged?.call();
      return;
    }

    await _ensureInit();
    try {
      await _tts.setSpeechRate(config.voiceSpeed.clamp(0.25, 0.85));
      await _tts.setPitch(config.voicePitch.clamp(0.7, 1.4));
      await _tts.speak(script);
    } catch (_) {
      _isSpeaking = false;
      onSpeakingStateChanged?.call();
    }
  }

  Future<void> stop() async {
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
