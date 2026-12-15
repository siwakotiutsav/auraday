import 'package:intl/intl.dart';
import '../models/models.dart';

/// Composes Koshira's structured Morning Briefing notification and daily summary
/// (text/notification-first, zero TTS/voice dependencies).
class MorningBriefingService {
  static String buildBriefingText({
    required MorningBriefingConfig config,
    required WeatherData weather,
    required bool useFahrenheit,
    required List<CalendarEvent> todayEvents,
    required List<TodoItem> todayTodos,
    required List<TodoItem> allTodos,
    List<ReminderItem> highPriorityReminders = const [],
    List<HabitItem> activeHabits = const [],
    FocusSettings focusSettings = const FocusSettings(),
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final timeFormat = DateFormat('h:mm a');
    final buf = StringBuffer();

    final greeting = current.hour < 12
        ? 'Good morning'
        : current.hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final namePart = config.greetingName.trim().isNotEmpty &&
            config.greetingName.trim().toLowerCase() != 'there'
        ? ', ${config.greetingName.trim()}'
        : '';
    buf.writeln('$greeting$namePart.');

    if (config.includeWeather) {
      final temp = weather.displayTemp(useFahrenheit).round();
      final unit = useFahrenheit ? '°F' : '°C';
      buf.writeln();
      buf.writeln('Weather:');
      buf.writeln('$temp$unit and ${weather.condition.toLowerCase()}.');
      if (config.includeWeatherTip) {
        buf.writeln(weather.weatherAwareTip);
      }
    }

    // Today's meetings, tasks, and focus blocks combined in clean bullet list
    final todayLines = <String>[];
    if (config.includeCalendar) {
      final sortedEvents = [...todayEvents]
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      for (final evt in sortedEvents.take(5)) {
        todayLines.add('${evt.title} at ${timeFormat.format(evt.startTime)}');
      }
    }
    if (config.includeTodos) {
      final pendingToday = todayTodos.where((t) => !t.isCompleted).toList();
      for (final t in pendingToday.take(5)) {
        todayLines.add(t.title);
      }
    }

    if (todayLines.isNotEmpty) {
      buf.writeln();
      buf.writeln('Today:');
      for (final line in todayLines) {
        buf.writeln('- $line');
      }
    }

    if (config.includePriorityReminders && highPriorityReminders.isNotEmpty) {
      buf.writeln();
      buf.writeln('High-Priority Reminders:');
      for (final r in highPriorityReminders.take(3)) {
        buf.writeln('- ${r.title} (${timeFormat.format(r.scheduledAt)})');
      }
    }

    if (config.includeHabitReminders) {
      final remainingHabits = activeHabits
          .where((h) => !h.isPaused && !h.isDoneOn(current))
          .toList();
      if (remainingHabits.isNotEmpty) {
        buf.writeln();
        buf.writeln('Habit Reminders:');
        for (final h in remainingHabits.take(3)) {
          final streak = h.currentStreak(current);
          buf.writeln(
            '- ${h.title}${streak > 0 ? ' ($streak-day streak)' : ''}',
          );
        }
      }
    }

    if (config.includeFocusSuggestions) {
      final topTask = allTodos
          .where((t) => !t.isCompleted)
          .toList()
        ..sort((a, b) => b.priority.index.compareTo(a.priority.index));
      buf.writeln();
      buf.writeln('Focus Session Suggestion:');
      if (topTask.isNotEmpty) {
        buf.writeln(
          '- ${focusSettings.focusMinutes}m ${focusSettings.mode.label} for "${topTask.first.title}"',
        );
      } else {
        buf.writeln(
          '- Schedule a ${focusSettings.focusMinutes}m ${focusSettings.mode.label} to protect deep work time.',
        );
      }
    }

    // Pending & overdue summary line
    final startOfToday = DateTime(current.year, current.month, current.day);
    final pendingCount = allTodos.where((t) => !t.isCompleted).length;
    final overdueCount = allTodos
        .where(
          (t) =>
              !t.isCompleted &&
              t.dueDate != null &&
              t.dueDate!.isBefore(startOfToday),
        )
        .length;

    buf.writeln();
    final pendingWord = pendingCount == 1 ? 'task' : 'tasks';
    final overdueWord = overdueCount == 1 ? 'task' : 'tasks';
    if (overdueCount > 0) {
      buf.write(
        'You have $pendingCount pending $pendingWord and $overdueCount overdue $overdueWord.',
      );
    } else {
      buf.write('You have $pendingCount pending $pendingWord and 0 overdue tasks.');
    }

    return buf.toString().trim();
  }

  /// Short one-line notification body for OS notification banners.
  static String buildNotificationSummary({
    required WeatherData weather,
    required bool useFahrenheit,
    required List<CalendarEvent> todayEvents,
    required List<TodoItem> allTodos,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final startOfToday = DateTime(current.year, current.month, current.day);
    final temp = weather.displayTemp(useFahrenheit).round();
    final unit = useFahrenheit ? '°F' : '°C';
    final pendingCount = allTodos.where((t) => !t.isCompleted).length;
    final overdueCount = allTodos
        .where(
          (t) =>
              !t.isCompleted &&
              t.dueDate != null &&
              t.dueDate!.isBefore(startOfToday),
        )
        .length;
    return '$temp$unit ${weather.condition} · ${todayEvents.length} meetings · '
        '$pendingCount pending${overdueCount > 0 ? ', $overdueCount overdue' : ''}';
  }
}
