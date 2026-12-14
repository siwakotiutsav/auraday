import '../models/models.dart';

class ParsedTaskInput {
  final String title;
  final DateTime? dueDate;
  final TaskPriority priority;
  final String? listTag;
  final RecurrenceRule recurrence;
  final bool inMyDay;

  const ParsedTaskInput({
    required this.title,
    this.dueDate,
    this.priority = TaskPriority.medium,
    this.listTag,
    this.recurrence = RecurrenceRule.none,
    this.inMyDay = true,
  });
}

class NaturalLanguageParser {
  static ParsedTaskInput parse(String raw, {DateTime? now}) {
    final base = now ?? DateTime.now();
    var working = raw.trim();
    if (working.isEmpty) {
      return const ParsedTaskInput(title: '');
    }

    TaskPriority priority = TaskPriority.medium;
    String? listTag;
    RecurrenceRule recurrence = RecurrenceRule.none;
    DateTime? parsedDate;
    int? parsedHour;
    int? parsedMinute;

    // 1. Priority flags: !urgent, !high, !medium, !low, !!!, !!, !
    final priorityRegex = RegExp(
      r'(?:^|\s)(!urgent|!high|!med(?:ium)?|!low|!!!|!!)(?=\s|$)',
      caseSensitive: false,
    );
    final priorityMatch = priorityRegex.firstMatch(working);
    if (priorityMatch != null) {
      final token = priorityMatch.group(1)!.toLowerCase();
      if (token == '!urgent' || token == '!!!') {
        priority = TaskPriority.urgent;
      } else if (token == '!high' || token == '!!') {
        priority = TaskPriority.high;
      } else if (token == '!low') {
        priority = TaskPriority.low;
      } else {
        priority = TaskPriority.medium;
      }
      working = working.replaceRange(priorityMatch.start, priorityMatch.end, ' ');
    }

    // 2. List hashtag: #Work, #Health, #Personal, etc.
    final tagRegex = RegExp(r'(?:^|\s)#([A-Za-z0-9_-]+)(?=\s|$)');
    final tagMatch = tagRegex.firstMatch(working);
    if (tagMatch != null) {
      listTag = tagMatch.group(1);
      working = working.replaceRange(tagMatch.start, tagMatch.end, ' ');
    }

    // 3. Recurrence patterns: every day, daily, weekdays, every week, weekly, monthly
    final recurRegex = RegExp(
      r'\b(every\s+day|daily|every\s+weekday|weekdays|every\s+week|weekly|every\s+month|monthly)\b',
      caseSensitive: false,
    );
    final recurMatch = recurRegex.firstMatch(working);
    if (recurMatch != null) {
      final token = recurMatch.group(1)!.toLowerCase();
      if (token.contains('weekday')) {
        recurrence = RecurrenceRule.weekdays;
      } else if (token.contains('day') || token == 'daily') {
        recurrence = RecurrenceRule.daily;
      } else if (token.contains('week')) {
        recurrence = RecurrenceRule.weekly;
      } else if (token.contains('month')) {
        recurrence = RecurrenceRule.monthly;
      }
      working = working.replaceRange(recurMatch.start, recurMatch.end, ' ');
    }

    // 4. Relative day keywords: today, tomorrow, tonight, in N days, next <weekday>, <weekday>
    final inDaysRegex = RegExp(r'\bin\s+(\d+)\s+days?\b', caseSensitive: false);
    final inDaysMatch = inDaysRegex.firstMatch(working);
    if (inDaysMatch != null) {
      final days = int.tryParse(inDaysMatch.group(1)!) ?? 1;
      parsedDate = DateTime(base.year, base.month, base.day).add(Duration(days: days));
      working = working.replaceRange(inDaysMatch.start, inDaysMatch.end, ' ');
    } else {
      final relDayRegex = RegExp(
        r'\b(today|tomorrow|tmr|tmrw|tonight)\b',
        caseSensitive: false,
      );
      final relMatch = relDayRegex.firstMatch(working);
      if (relMatch != null) {
        final token = relMatch.group(1)!.toLowerCase();
        if (token == 'today') {
          parsedDate = DateTime(base.year, base.month, base.day);
        } else if (token == 'tonight') {
          parsedDate = DateTime(base.year, base.month, base.day);
          parsedHour = 20;
          parsedMinute = 0;
        } else {
          parsedDate =
              DateTime(base.year, base.month, base.day).add(const Duration(days: 1));
        }
        working = working.replaceRange(relMatch.start, relMatch.end, ' ');
      } else {
        final weekdayRegex = RegExp(
          r'\b(?:next\s+)?(monday|mon|tuesday|tue|tues|wednesday|wed|thursday|thu|thur|thurs|friday|fri|saturday|sat|sunday|sun)\b',
          caseSensitive: false,
        );
        final wdMatch = weekdayRegex.firstMatch(working);
        if (wdMatch != null) {
          final targetWd = _weekdayFromString(wdMatch.group(1)!.toLowerCase());
          if (targetWd != null) {
            var delta = (targetWd - base.weekday) % 7;
            if (delta <= 0) delta += 7;
            parsedDate = DateTime(base.year, base.month, base.day)
                .add(Duration(days: delta));
            working = working.replaceRange(wdMatch.start, wdMatch.end, ' ');
          }
        }
      }
    }

    // 5. Explicit time: 7am, 7:30pm, 14:00, at 9am
    final timeRegex = RegExp(
      r'\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b|\b(?:at\s+)(\d{1,2}):(\d{2})\b',
      caseSensitive: false,
    );
    final timeMatch = timeRegex.firstMatch(working);
    if (timeMatch != null) {
      if (timeMatch.group(1) != null) {
        var h = int.parse(timeMatch.group(1)!);
        final m = int.tryParse(timeMatch.group(2) ?? '0') ?? 0;
        final meridiem = timeMatch.group(3)!.toLowerCase();
        if (meridiem == 'pm' && h < 12) h += 12;
        if (meridiem == 'am' && h == 12) h = 0;
        if (h >= 0 && h <= 23 && m >= 0 && m <= 59) {
          parsedHour = h;
          parsedMinute = m;
          working = working.replaceRange(timeMatch.start, timeMatch.end, ' ');
        }
      } else if (timeMatch.group(4) != null) {
        final h = int.parse(timeMatch.group(4)!);
        final m = int.parse(timeMatch.group(5)!);
        if (h >= 0 && h <= 23 && m >= 0 && m <= 59) {
          parsedHour = h;
          parsedMinute = m;
          working = working.replaceRange(timeMatch.start, timeMatch.end, ' ');
        }
      }
    }

    DateTime? finalDue;
    if (parsedDate != null || parsedHour != null) {
      final d = parsedDate ?? DateTime(base.year, base.month, base.day);
      finalDue = DateTime(
        d.year,
        d.month,
        d.day,
        parsedHour ?? 9,
        parsedMinute ?? 0,
      );
    }

    final cleanTitle = working.replaceAll(RegExp(r'\s+'), ' ').trim();
    final isToday = finalDue == null ||
        (finalDue.year == base.year &&
            finalDue.month == base.month &&
            finalDue.day == base.day);

    return ParsedTaskInput(
      title: cleanTitle.isEmpty ? raw.trim() : cleanTitle,
      dueDate: finalDue,
      priority: priority,
      listTag: listTag,
      recurrence: recurrence,
      inMyDay: isToday,
    );
  }

  static int? _weekdayFromString(String token) {
    switch (token) {
      case 'monday':
      case 'mon':
        return DateTime.monday;
      case 'tuesday':
      case 'tue':
      case 'tues':
        return DateTime.tuesday;
      case 'wednesday':
      case 'wed':
        return DateTime.wednesday;
      case 'thursday':
      case 'thu':
      case 'thur':
      case 'thurs':
        return DateTime.thursday;
      case 'friday':
      case 'fri':
        return DateTime.friday;
      case 'saturday':
      case 'sat':
        return DateTime.saturday;
      case 'sunday':
      case 'sun':
        return DateTime.sunday;
      default:
        return null;
    }
  }
}
