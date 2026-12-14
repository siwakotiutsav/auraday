import 'package:intl/intl.dart';

enum RecurrenceFrequency {
  none,
  daily,
  weekdays,
  weekly,
  monthly,
  yearly,
  custom,
}

enum RecurrenceUnit { days, weeks, months, years }

class RecurrenceConfig {
  final RecurrenceFrequency frequency;
  final int interval; // e.g. every 2 weeks
  final RecurrenceUnit customUnit;
  final List<int> weekdays; // 1=Mon ... 7=Sun
  final int? nthWeekdayOfMonth; // e.g. 1 = first, 2 = second, -1 = last
  final int? weekdayOfMonth; // 1=Mon ... 7=Sun
  final int? endAfterOccurrences;
  final DateTime? endOnDate;
  final int completedOccurrences;

  const RecurrenceConfig({
    this.frequency = RecurrenceFrequency.none,
    this.interval = 1,
    this.customUnit = RecurrenceUnit.days,
    this.weekdays = const [],
    this.nthWeekdayOfMonth,
    this.weekdayOfMonth,
    this.endAfterOccurrences,
    this.endOnDate,
    this.completedOccurrences = 0,
  });

  bool get isRecurring => frequency != RecurrenceFrequency.none;

  bool get hasEnded {
    if (!isRecurring) return true;
    if (endAfterOccurrences != null &&
        completedOccurrences >= endAfterOccurrences!) {
      return true;
    }
    if (endOnDate != null && DateTime.now().isAfter(endOnDate!)) {
      return true;
    }
    return false;
  }

  String get humanSummary {
    if (!isRecurring) return 'Does not repeat';
    final buf = StringBuffer();
    switch (frequency) {
      case RecurrenceFrequency.none:
        return 'Does not repeat';
      case RecurrenceFrequency.daily:
        buf.write(interval <= 1 ? 'Every day' : 'Every $interval days');
      case RecurrenceFrequency.weekdays:
        buf.write('Every weekday (Mon–Fri)');
      case RecurrenceFrequency.weekly:
        if (weekdays.length == 1) {
          buf.write(
            interval <= 1
                ? 'Every ${_weekdayFull(weekdays.first)}'
                : 'Every $interval weeks on ${_weekdayFull(weekdays.first)}',
          );
        } else if (weekdays.length > 1) {
          final names = weekdays.map(_weekdayShort).join(', ');
          buf.write(
            interval <= 1
                ? 'Every week on $names'
                : 'Every $interval weeks on $names',
          );
        } else {
          buf.write(interval <= 1 ? 'Every week' : 'Every $interval weeks');
        }
      case RecurrenceFrequency.monthly:
        if (nthWeekdayOfMonth != null && weekdayOfMonth != null) {
          buf.write(
            '${_ordinal(nthWeekdayOfMonth!)} ${_weekdayFull(weekdayOfMonth!)} of every ${interval <= 1 ? 'month' : '$interval months'}',
          );
        } else {
          buf.write(interval <= 1 ? 'Every month' : 'Every $interval months');
        }
      case RecurrenceFrequency.yearly:
        buf.write(interval <= 1 ? 'Every year' : 'Every $interval years');
      case RecurrenceFrequency.custom:
        final unitName = switch (customUnit) {
          RecurrenceUnit.days => interval == 1 ? 'day' : 'days',
          RecurrenceUnit.weeks => interval == 1 ? 'week' : 'weeks',
          RecurrenceUnit.months => interval == 1 ? 'month' : 'months',
          RecurrenceUnit.years => interval == 1 ? 'year' : 'years',
        };
        buf.write('Every $interval $unitName');
        if (customUnit == RecurrenceUnit.weeks && weekdays.isNotEmpty) {
          buf.write(' (${weekdays.map(_weekdayShort).join(', ')})');
        }
    }

    if (endAfterOccurrences != null) {
      buf.write(' · $endAfterOccurrences times');
    } else if (endOnDate != null) {
      buf.write(' · until ${DateFormat('MMM d, y').format(endOnDate!)}');
    }
    return buf.toString();
  }

  /// Computes the next scheduled DateTime after [from] according to this rule.
  /// Returns null if the series is non-recurring or has reached its end limit.
  DateTime? nextOccurrence(DateTime from) {
    if (!isRecurring) return null;
    if (endAfterOccurrences != null &&
        completedOccurrences + 1 >= endAfterOccurrences!) {
      return null;
    }

    DateTime candidate;
    final step = interval < 1 ? 1 : interval;

    switch (frequency) {
      case RecurrenceFrequency.none:
        return null;
      case RecurrenceFrequency.daily:
        candidate = from.add(Duration(days: step));
      case RecurrenceFrequency.weekdays:
        candidate = from.add(const Duration(days: 1));
        while (candidate.weekday == DateTime.saturday ||
            candidate.weekday == DateTime.sunday) {
          candidate = candidate.add(const Duration(days: 1));
        }
      case RecurrenceFrequency.weekly:
        candidate = _nextWeekly(from, step, weekdays);
      case RecurrenceFrequency.monthly:
        if (nthWeekdayOfMonth != null && weekdayOfMonth != null) {
          final targetMonth = DateTime(from.year, from.month + step, 1);
          final resolved = _nthWeekdayInMonth(
            targetMonth.year,
            targetMonth.month,
            nthWeekdayOfMonth!,
            weekdayOfMonth!,
          );
          candidate = DateTime(
            resolved.year,
            resolved.month,
            resolved.day,
            from.hour,
            from.minute,
          );
        } else {
          final targetMonthFirst = DateTime(from.year, from.month + step, 1);
          final maxDay =
              DateTime(targetMonthFirst.year, targetMonthFirst.month + 1, 0).day;
          candidate = DateTime(
            targetMonthFirst.year,
            targetMonthFirst.month,
            from.day.clamp(1, maxDay),
            from.hour,
            from.minute,
          );
        }
      case RecurrenceFrequency.yearly:
        candidate = DateTime(
          from.year + step,
          from.month,
          from.day,
          from.hour,
          from.minute,
        );
      case RecurrenceFrequency.custom:
        switch (customUnit) {
          case RecurrenceUnit.days:
            candidate = from.add(Duration(days: step));
          case RecurrenceUnit.weeks:
            candidate = _nextWeekly(from, step, weekdays);
          case RecurrenceUnit.months:
            final targetFirst = DateTime(from.year, from.month + step, 1);
            final maxDay =
                DateTime(targetFirst.year, targetFirst.month + 1, 0).day;
            candidate = DateTime(
              targetFirst.year,
              targetFirst.month,
              from.day.clamp(1, maxDay),
              from.hour,
              from.minute,
            );
          case RecurrenceUnit.years:
            candidate = DateTime(
              from.year + step,
              from.month,
              from.day,
              from.hour,
              from.minute,
            );
        }
    }

    if (endOnDate != null && candidate.isAfter(endOnDate!)) {
      return null;
    }
    return candidate;
  }

  static DateTime _nextWeekly(DateTime from, int weekInterval, List<int> days) {
    if (days.isEmpty) {
      return from.add(Duration(days: 7 * weekInterval));
    }
    final sorted = List<int>.from(days)..sort();
    // Look for a later weekday in the same week first
    for (final wd in sorted) {
      if (wd > from.weekday) {
        return from.add(Duration(days: wd - from.weekday));
      }
    }
    // Otherwise jump forward by weekInterval weeks to the first selected weekday
    final daysToNextMonday = 8 - from.weekday;
    final nextCycleMonday = from.add(
      Duration(days: daysToNextMonday + (weekInterval - 1) * 7),
    );
    return nextCycleMonday.add(Duration(days: sorted.first - 1));
  }

  static DateTime _nthWeekdayInMonth(
    int year,
    int month,
    int nth,
    int targetWeekday,
  ) {
    if (nth == -1) {
      var cursor = DateTime(year, month + 1, 0);
      while (cursor.weekday != targetWeekday) {
        cursor = cursor.subtract(const Duration(days: 1));
      }
      return cursor;
    }
    var cursor = DateTime(year, month, 1);
    while (cursor.weekday != targetWeekday) {
      cursor = cursor.add(const Duration(days: 1));
    }
    final resolved = cursor.add(Duration(days: (nth - 1) * 7));
    if (resolved.month != month) {
      return cursor.add(Duration(days: (nth - 2) * 7));
    }
    return resolved;
  }

  RecurrenceConfig copyWith({
    RecurrenceFrequency? frequency,
    int? interval,
    RecurrenceUnit? customUnit,
    List<int>? weekdays,
    int? nthWeekdayOfMonth,
    bool clearNthWeekday = false,
    int? weekdayOfMonth,
    int? endAfterOccurrences,
    bool clearEndAfter = false,
    DateTime? endOnDate,
    bool clearEndDate = false,
    int? completedOccurrences,
  }) {
    return RecurrenceConfig(
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      customUnit: customUnit ?? this.customUnit,
      weekdays: weekdays ?? this.weekdays,
      nthWeekdayOfMonth: clearNthWeekday
          ? null
          : (nthWeekdayOfMonth ?? this.nthWeekdayOfMonth),
      weekdayOfMonth: clearNthWeekday
          ? null
          : (weekdayOfMonth ?? this.weekdayOfMonth),
      endAfterOccurrences: clearEndAfter
          ? null
          : (endAfterOccurrences ?? this.endAfterOccurrences),
      endOnDate: clearEndDate ? null : (endOnDate ?? this.endOnDate),
      completedOccurrences: completedOccurrences ?? this.completedOccurrences,
    );
  }

  Map<String, dynamic> toJson() => {
        'frequency': frequency.name,
        'interval': interval,
        'customUnit': customUnit.name,
        'weekdays': weekdays,
        'nthWeekdayOfMonth': nthWeekdayOfMonth,
        'weekdayOfMonth': weekdayOfMonth,
        'endAfterOccurrences': endAfterOccurrences,
        'endOnDate': endOnDate?.toIso8601String(),
        'completedOccurrences': completedOccurrences,
      };

  factory RecurrenceConfig.fromJson(Map<String, dynamic> json) =>
      RecurrenceConfig(
        frequency: RecurrenceFrequency.values.firstWhere(
          (f) => f.name == json['frequency'],
          orElse: () => RecurrenceFrequency.none,
        ),
        interval: json['interval'] as int? ?? 1,
        customUnit: RecurrenceUnit.values.firstWhere(
          (u) => u.name == json['customUnit'],
          orElse: () => RecurrenceUnit.days,
        ),
        weekdays: (json['weekdays'] as List<dynamic>? ?? []).cast<int>(),
        nthWeekdayOfMonth: json['nthWeekdayOfMonth'] as int?,
        weekdayOfMonth: json['weekdayOfMonth'] as int?,
        endAfterOccurrences: json['endAfterOccurrences'] as int?,
        endOnDate: json['endOnDate'] != null
            ? DateTime.tryParse(json['endOnDate'] as String)
            : null,
        completedOccurrences: json['completedOccurrences'] as int? ?? 0,
      );

  static String _weekdayShort(int wd) =>
      const ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][wd.clamp(1, 7)];

  static String _weekdayFull(int wd) => const [
        '',
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ][wd.clamp(1, 7)];

  static String _ordinal(int n) {
    if (n == -1) return 'Last';
    return switch (n) {
      1 => 'First',
      2 => 'Second',
      3 => 'Third',
      4 => 'Fourth',
      _ => '${n}th',
    };
  }
}
