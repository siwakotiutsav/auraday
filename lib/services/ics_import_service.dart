import 'package:uuid/uuid.dart';
import '../models/models.dart';

/// Pure-Dart RFC 5545 `.ics` (iCalendar) parser so users can import existing
/// calendars from Apple Calendar, Google Calendar, Outlook, or university feeds
/// on Android, iOS, Windows, macOS, and Linux.
class IcsImportService {
  static const _uuid = Uuid();

  static List<CalendarEvent> parseIcs(
    String icsContent, {
    TaskSource source = TaskSource.local,
  }) {
    final unfolded = icsContent
        .replaceAll('\r\n ', '')
        .replaceAll('\r\n\t', '')
        .replaceAll('\n ', '')
        .replaceAll('\n\t', '');
    final lines = unfolded.split(RegExp(r'\r?\n'));

    final events = <CalendarEvent>[];
    bool inEvent = false;
    String? summary;
    String description = '';
    String location = '';
    DateTime? dtStart;
    DateTime? dtEnd;
    bool allDay = false;

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line == 'BEGIN:VEVENT') {
        inEvent = true;
        summary = null;
        description = '';
        location = '';
        dtStart = null;
        dtEnd = null;
        allDay = false;
        continue;
      }
      if (line == 'END:VEVENT') {
        if (inEvent && summary != null && dtStart != null) {
          events.add(
            CalendarEvent(
              id: 'ics_${_uuid.v4()}',
              title: summary,
              description: description,
              location: location,
              startTime: dtStart,
              endTime: dtEnd ?? dtStart.add(const Duration(hours: 1)),
              isAllDay: allDay,
              source: source,
            ),
          );
        }
        inEvent = false;
        continue;
      }
      if (!inEvent) continue;

      final colonIdx = line.indexOf(':');
      if (colonIdx <= 0) continue;
      final keyPart = line.substring(0, colonIdx).toUpperCase();
      final val = line.substring(colonIdx + 1).replaceAll(r'\n', '\n').replaceAll(r'\,', ',');

      if (keyPart == 'SUMMARY' || keyPart.startsWith('SUMMARY;')) {
        summary = val;
      } else if (keyPart == 'DESCRIPTION' || keyPart.startsWith('DESCRIPTION;')) {
        description = val;
      } else if (keyPart == 'LOCATION' || keyPart.startsWith('LOCATION;')) {
        location = val;
      } else if (keyPart == 'DTSTART' || keyPart.startsWith('DTSTART;')) {
        final parsed = _parseIcsDate(val);
        dtStart = parsed.date;
        allDay = parsed.isAllDay;
      } else if (keyPart == 'DTEND' || keyPart.startsWith('DTEND;')) {
        dtEnd = _parseIcsDate(val).date;
      }
    }
    return events;
  }

  static ({DateTime? date, bool isAllDay}) _parseIcsDate(String raw) {
    final cleaned = raw.trim();
    // YYYYMMDD (all-day)
    if (RegExp(r'^\d{8}$').hasMatch(cleaned)) {
      final y = int.parse(cleaned.substring(0, 4));
      final m = int.parse(cleaned.substring(4, 6));
      final d = int.parse(cleaned.substring(6, 8));
      return (date: DateTime(y, m, d, 9, 0), isAllDay: true);
    }
    // YYYYMMDDTHHMMSS(Z)
    final match = RegExp(r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})(Z?)$')
        .firstMatch(cleaned);
    if (match != null) {
      final y = int.parse(match.group(1)!);
      final mo = int.parse(match.group(2)!);
      final d = int.parse(match.group(3)!);
      final h = int.parse(match.group(4)!);
      final mi = int.parse(match.group(5)!);
      final s = int.parse(match.group(6)!);
      final isUtc = match.group(7) == 'Z';
      final dt = isUtc
          ? DateTime.utc(y, mo, d, h, mi, s).toLocal()
          : DateTime(y, mo, d, h, mi, s);
      return (date: dt, isAllDay: false);
    }
    return (date: DateTime.tryParse(cleaned), isAllDay: false);
  }
}
