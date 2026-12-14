import 'package:uuid/uuid.dart';
import '../models/models.dart';
import 'platform_notify.dart';

class ReminderService {
  static const _uuid = Uuid();

  /// Applies smart scheduling: if [proposed] falls inside Quiet Hours and the
  /// reminder isn't an allowed Morning Briefing, defers to Quiet Hours end.
  static DateTime smartScheduleTime({
    required DateTime proposed,
    required ReminderType type,
    required QuietHoursConfig quietHours,
  }) {
    if (type == ReminderType.morningBriefing &&
        quietHours.allowMorningBriefing) {
      return proposed;
    }
    if (quietHours.isQuietAt(proposed)) {
      return quietHours.nextActiveTime(proposed);
    }
    return proposed;
  }

  /// Generates smart reminders automatically from upcoming tasks, meetings,
  /// habits, and morning briefing alarms without duplicating existing entries.
  static List<ReminderItem> syncSmartReminders({
    required List<ReminderItem> existing,
    required List<TodoItem> todos,
    required List<CalendarEvent> events,
    required List<HabitItem> habits,
    required List<AlarmModel> alarms,
    required QuietHoursConfig quietHours,
    DateTime? now,
  }) {
    final base = now ?? DateTime.now();
    final updated = List<ReminderItem>.from(existing);
    final linkedIds = updated
        .where((r) => r.linkedEntityId != null)
        .map((r) => r.linkedEntityId!)
        .toSet();

    // 1. Upcoming Task Reminders (30 min before due date)
    for (final todo in todos) {
      if (todo.isCompleted || todo.dueDate == null) continue;
      final key = 'task_${todo.id}';
      if (linkedIds.contains(key)) continue;
      final rawTime =
          todo.reminderAt ?? todo.dueDate!.subtract(const Duration(minutes: 30));
      if (rawTime.isAfter(base.subtract(const Duration(hours: 2))) &&
          rawTime.isBefore(base.add(const Duration(days: 7)))) {
        updated.add(
          ReminderItem(
            id: _uuid.v4(),
            title: todo.title,
            body: todo.isRecurring
                ? 'Recurring task · ${todo.recurrenceSummary}'
                : 'Task due soon · ${todo.priority.label} priority',
            type: ReminderType.task,
            scheduledAt: smartScheduleTime(
              proposed: rawTime,
              type: ReminderType.task,
              quietHours: quietHours,
            ),
            linkedEntityId: key,
          ),
        );
        linkedIds.add(key);
      }
    }

    // 2. Meeting Reminders (15 min before Outlook/Google/Local calendar events)
    for (final evt in events) {
      if (evt.isCompleted) continue;
      final key = 'evt_${evt.id}';
      if (linkedIds.contains(key)) continue;
      final rawTime = evt.startTime.subtract(const Duration(minutes: 15));
      if (rawTime.isAfter(base.subtract(const Duration(hours: 1))) &&
          rawTime.isBefore(base.add(const Duration(days: 3)))) {
        updated.add(
          ReminderItem(
            id: _uuid.v4(),
            title: 'Meeting: ${evt.title}',
            body:
                'Starts in 15 min · ${evt.source.label}${evt.location.isNotEmpty ? ' · ${evt.location}' : ''}',
            type: ReminderType.meeting,
            scheduledAt: smartScheduleTime(
              proposed: rawTime,
              type: ReminderType.meeting,
              quietHours: quietHours,
            ),
            linkedEntityId: key,
          ),
        );
        linkedIds.add(key);
      }
    }

    // 3. Habit Reminder (daily evening check-in for unfinished habits)
    final unfinishedHabits = habits.where((h) => !h.isDoneOn(base)).toList();
    final habitKey = 'habit_daily_${base.year}_${base.month}_${base.day}';
    if (unfinishedHabits.isNotEmpty && !linkedIds.contains(habitKey)) {
      final eveningCheck = DateTime(base.year, base.month, base.day, 19, 30);
      updated.add(
        ReminderItem(
          id: _uuid.v4(),
          title: 'Keep your habit streak alive!',
          body:
              '${unfinishedHabits.length} habits left today: ${unfinishedHabits.take(2).map((h) => h.title).join(', ')}',
          type: ReminderType.habit,
          scheduledAt: smartScheduleTime(
            proposed: eveningCheck,
            type: ReminderType.habit,
            quietHours: quietHours,
          ),
          linkedEntityId: habitKey,
        ),
      );
    }

    // 4. Morning Briefing Notification
    final activeAlarms = alarms.where((a) => a.enabled).toList();
    final briefKey = 'briefing_${base.year}_${base.month}_${base.day}';
    if (activeAlarms.isNotEmpty && !linkedIds.contains(briefKey)) {
      final first = activeAlarms.first;
      var target = DateTime(
        base.year,
        base.month,
        base.day,
        first.hour,
        first.minute,
      );
      if (target.isBefore(base)) {
        target = target.add(const Duration(days: 1));
      }
      updated.add(
        ReminderItem(
          id: _uuid.v4(),
          title: 'Morning Voice Briefing Ready',
          body: 'Tap to hear weather, Outlook/Google calendar & today\'s to-dos',
          type: ReminderType.morningBriefing,
          scheduledAt: smartScheduleTime(
            proposed: target,
            type: ReminderType.morningBriefing,
            quietHours: quietHours,
          ),
          linkedEntityId: briefKey,
        ),
      );
    }

    updated.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return updated;
  }

  static Future<void> notifyOsIfAllowed({
    required ReminderItem reminder,
    required QuietHoursConfig quietHours,
  }) async {
    if (reminder.type != ReminderType.morningBriefing &&
        quietHours.isQuietAt(DateTime.now())) {
      return;
    }
    await dispatchOsNotification(title: reminder.title, body: reminder.body);
  }
}
