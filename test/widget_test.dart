import 'package:auraday/main.dart';
import 'package:auraday/models/models.dart';
import 'package:auraday/screens/dashboard_screen.dart';
import 'package:auraday/screens/settings_sync_screen.dart';
import 'package:auraday/services/google_cloud_sync_service.dart';
import 'package:auraday/services/ics_import_service.dart';
import 'package:auraday/services/morning_briefing_service.dart';
import 'package:auraday/services/natural_language_parser.dart';
import 'package:auraday/services/productivity_command_engine.dart';
import 'package:auraday/services/reminder_service.dart';
import 'package:auraday/services/update_service.dart';
import 'package:auraday/services/weather_service.dart';
import 'package:auraday/state/aura_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('NaturalLanguageParser & Advanced Recurring Tasks', () {
    test('extracts time, date, priority, list tag & daily recurrence', () {
      final base = DateTime(2026, 12, 14, 9, 0);
      final parsed = NaturalLanguageParser.parse(
        'Gym tomorrow 7am !high #Health every day',
        now: base,
      );

      expect(parsed.title, 'Gym');
      expect(parsed.dueDate, DateTime(2026, 12, 15, 7, 0));
      expect(parsed.priority, TaskPriority.high);
      expect(parsed.listTag, 'Health');
      expect(parsed.recurrenceConfig.frequency, RecurrenceFrequency.daily);
    });

    test('parses advanced natural language recurrence expressions', () {
      final base = DateTime(2026, 12, 14, 9, 0);

      final weekday8am = NaturalLanguageParser.parse(
        'Standup every weekday at 8 AM',
        now: base,
      );
      expect(weekday8am.recurrenceConfig.frequency, RecurrenceFrequency.weekdays);
      expect(weekday8am.dueDate?.hour, 8);

      final firstMon = NaturalLanguageParser.parse(
        'Budget review First Monday of every month',
        now: base,
      );
      expect(firstMon.recurrenceConfig.frequency, RecurrenceFrequency.monthly);
      expect(firstMon.recurrenceConfig.nthWeekdayOfMonth, 1);
      expect(firstMon.recurrenceConfig.weekdayOfMonth, DateTime.monday);

      final every2Weeks = NaturalLanguageParser.parse(
        'Water plants Every 2 weeks',
        now: base,
      );
      expect(every2Weeks.recurrenceConfig.frequency, RecurrenceFrequency.custom);
      expect(every2Weeks.recurrenceConfig.interval, 2);
      expect(every2Weeks.recurrenceConfig.customUnit, RecurrenceUnit.weeks);

      final rent = NaturalLanguageParser.parse('Pay rent monthly', now: base);
      expect(rent.title, 'Pay rent');
      expect(rent.recurrenceConfig.frequency, RecurrenceFrequency.monthly);
    });

    test('computes next occurrence & honors occurrence limits', () {
      const weekdayRule = RecurrenceConfig(
        frequency: RecurrenceFrequency.weekdays,
        weekdays: [1, 2, 3, 4, 5],
      );
      final next = weekdayRule.nextOccurrence(DateTime(2026, 12, 18, 8, 0));
      expect(next, DateTime(2026, 12, 21, 8, 0));

      const firstMonRule = RecurrenceConfig(
        frequency: RecurrenceFrequency.monthly,
        nthWeekdayOfMonth: 1,
        weekdayOfMonth: DateTime.monday,
      );
      final nextMon = firstMonRule.nextOccurrence(DateTime(2026, 12, 7, 9, 0));
      expect(nextMon, DateTime(2027, 1, 4, 9, 0));

      const capped = RecurrenceConfig(
        frequency: RecurrenceFrequency.daily,
        endAfterOccurrences: 2,
        completedOccurrences: 1,
      );
      expect(capped.nextOccurrence(DateTime(2026, 12, 14)), isNull);
    });
  });

  group('Morning Briefing Notification, Weather & ICS Import', () {
    test('composes structured Morning Briefing with weather, meetings, tasks, habits, focus & overdue counts', () {
      final weather = WeatherService.fallbackWeather(city: 'Austin');
      final now = DateTime(2026, 12, 15, 7, 30);
      final events = [
        CalendarEvent(
          id: 'e1',
          title: 'Physics meeting',
          startTime: DateTime(2026, 12, 15, 10, 0),
          endTime: DateTime(2026, 12, 15, 11, 0),
          source: TaskSource.google,
        ),
      ];
      final todos = [
        TodoItem(
          id: 't1',
          title: 'Submit lab grading',
          priority: TaskPriority.high,
          dueDate: DateTime(2026, 12, 15, 12, 0),
          createdAt: now,
        ),
        TodoItem(
          id: 't2',
          title: 'Overdue report',
          priority: TaskPriority.urgent,
          dueDate: DateTime(2026, 12, 13, 12, 0),
          createdAt: now,
        ),
      ];
      final text = MorningBriefingService.buildBriefingText(
        config: const MorningBriefingConfig(
          greetingName: 'Utsav',
          wakeUpHour: 7,
          briefingHour: 7,
          briefingMinute: 15,
          daysOfOperation: [1, 2, 3, 4, 5],
        ),
        weather: weather,
        useFahrenheit: true,
        todayEvents: events,
        todayTodos: [todos.first],
        allTodos: todos,
        activeHabits: const [
          HabitItem(id: 'h1', title: 'Morning walk', iconName: 'walk'),
        ],
        now: now,
      );

      expect(text, contains('Good morning, Utsav.'));
      expect(text, contains('Weather:'));
      expect(text, contains('Physics meeting at 10:00 AM'));
      expect(text, contains('Submit lab grading'));
      expect(text, contains('Habit Reminders:'));
      expect(text, contains('Focus Session Suggestion:'));
      expect(text, contains('You have 2 pending tasks and 1 overdue task.'));
    });

    test('parses RFC 5545 .ics calendar events accurately', () {
      const sampleIcs = '''BEGIN:VCALENDAR
BEGIN:VEVENT
SUMMARY:Algorithms Lecture
DTSTART:20261215T100000
DTEND:20261215T113000
LOCATION:Hall 101
END:VEVENT
END:VCALENDAR''';
      final parsed = IcsImportService.parseIcs(sampleIcs);
      expect(parsed.length, 1);
      expect(parsed.first.title, 'Algorithms Lecture');
      expect(parsed.first.location, 'Hall 101');
      expect(parsed.first.startTime, DateTime(2026, 12, 15, 10, 0));
    });
  });

  group('Notifications (6 Types), Quiet Hours, Minimal Permissions & Sync', () {
    test('supports all 6 notification types, Quiet Hours & Reschedule', () async {
      expect(ReminderType.values.length, 6);
      expect(
        ReminderType.values,
        containsAll([
          ReminderType.task,
          ReminderType.meeting,
          ReminderType.habit,
          ReminderType.focusSessionStart,
          ReminderType.morningBriefing,
          ReminderType.dailyPlanning,
        ]),
      );

      const quiet = QuietHoursConfig(
        enabled: true,
        startHour: 22,
        endHour: 7,
        allowMorningBriefing: true,
      );
      final lateNight = DateTime(2026, 12, 14, 23, 30);

      final taskTime = ReminderService.smartScheduleTime(
        proposed: lateNight,
        type: ReminderType.task,
        quietHours: quiet,
      );
      expect(taskTime, DateTime(2026, 12, 15, 7, 0));

      final briefingTime = ReminderService.smartScheduleTime(
        proposed: DateTime(2026, 12, 15, 6, 30),
        type: ReminderType.morningBriefing,
        quietHours: quiet,
      );
      expect(briefingTime, DateTime(2026, 12, 15, 6, 30));

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await provider.addCustomReminder(
        title: 'Daily Planning Check',
        type: ReminderType.dailyPlanning,
        scheduledAt: DateTime(2026, 12, 16, 18, 0),
      );
      final remId = provider.reminders.first.id;
      final movedTo = DateTime(2026, 12, 17, 9, 0);
      await provider.rescheduleReminder(remId, movedTo);
      expect(provider.reminders.first.scheduledAt, movedTo);

      // Minimal permissions defaults
      expect(provider.permissions.notificationsEnabled, isTrue);
      expect(provider.permissions.alarmsEnabled, isTrue);
      expect(provider.permissions.optionalLocationForWeather, isFalse);
      provider.dispose();
    });

    test('Completing a recurring task automatically spawns the next occurrence', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      final created = await provider.addFullTodo(
        title: 'Weekly Team Sync Prep',
        dueDate: DateTime(2026, 12, 14, 9, 0),
        recurrenceConfig: const RecurrenceConfig(
          frequency: RecurrenceFrequency.weekly,
          weekdays: [DateTime.monday],
        ),
      );
      final countBefore = provider.todos.length;
      await provider.toggleTodoCompleted(created.id);

      expect(provider.todos.length, countBefore + 1);
      final spawned = provider.todos.first;
      expect(spawned.title, 'Weekly Team Sync Prep');
      expect(spawned.isCompleted, isFalse);
      expect(spawned.dueDate, DateTime(2026, 12, 21, 9, 0));

      provider.dispose();
    });

    test('Google OAuth detects missing Client ID gracefully without asking user for Client ID', () async {
      final result = await GoogleCloudSyncService.signInWithGoogle(
        clientId: '',
        allowBundledFallback: false,
      );
      expect(result.status, GoogleAuthStatus.needsSetup);
      expect(result.friendlyMessage, isNotEmpty);
      expect(result.friendlyMessage!.contains('OAuth Client ID'), isFalse);
    });

    test('Cloud snapshot merges tasks & habit streaks across devices', () {
      final local = CloudSyncSnapshot(
        updatedAt: DateTime(2026, 12, 14, 9, 30),
        lists: const [],
        todos: [
          TodoItem(id: 'win', title: 'Windows Task', createdAt: DateTime(2026, 12, 14)),
        ],
        localEvents: const [],
        alarms: const [],
        habits: const [
          HabitItem(id: 'h1', title: 'Water', iconName: 'water', completedDates: ['2026-12-13']),
        ],
        briefingConfig: const MorningBriefingConfig(),
        prefs: const {},
      );
      final remote = CloudSyncSnapshot(
        updatedAt: DateTime(2026, 12, 14, 10, 30),
        lists: const [],
        todos: [
          TodoItem(id: 'and', title: 'Android Task', createdAt: DateTime(2026, 12, 14)),
        ],
        localEvents: const [],
        alarms: const [],
        habits: const [
          HabitItem(id: 'h1', title: 'Water', iconName: 'water', completedDates: ['2026-12-14']),
        ],
        briefingConfig: const MorningBriefingConfig(greetingName: 'Utsav'),
        prefs: const {},
      );
      final merged = GoogleCloudSyncService.mergeSnapshots(local: local, remote: remote);
      expect(merged.todos.length, 2);
      expect(merged.habits.first.completedDates, ['2026-12-13', '2026-12-14']);
    });
  });

  group('Koshira Productivity Assistant (Direct Actions & Focus Mode)', () {
    test('executes Tasks, Calendar, Habits, Reminders, Focus & Planning actions directly', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // 1. Create, Edit, Prioritize, Complete Task
      final c1 = await provider.executeProductivityCommand(
        'Create a task to finish my physics report tomorrow',
      );
      expect(c1.succeeded, isTrue);
      expect(c1.command.intent, ProductivityCommandIntent.createTask);

      final cEdit = await provider.executeProductivityCommand(
        'Rename task physics report to final physics lab report',
      );
      expect(cEdit.succeeded, isTrue);
      expect(
        provider.todos.any((t) => t.title.contains('final physics lab report')),
        isTrue,
      );

      final cPrio = await provider.executeProductivityCommand(
        'Prioritize final physics lab report as urgent',
      );
      expect(cPrio.succeeded, isTrue);
      expect(
        provider.todos
            .firstWhere((t) => t.title.contains('final physics lab report'))
            .priority,
        TaskPriority.urgent,
      );

      final cComplete = await provider.executeProductivityCommand(
        'Mark final physics lab report complete',
      );
      expect(cComplete.succeeded, isTrue);
      expect(
        provider.todos
            .firstWhere((t) => t.title.contains('final physics lab report'))
            .isCompleted,
        isTrue,
      );

      // 2. Reminders: Create & Modify
      final cRem = await provider.executeProductivityCommand(
        'Remind me to submit lab grading tomorrow 9 AM',
      );
      expect(cRem.succeeded, isTrue);
      expect(cRem.command.intent, ProductivityCommandIntent.createReminder);

      final cModRem = await provider.executeProductivityCommand(
        'Modify reminder submit lab grading tomorrow 11 AM',
      );
      expect(cModRem.succeeded, isTrue);

      // 3. Calendar: Create & Move
      await provider.addCalendarEvent(
        title: 'Dentist Appointment',
        startTime: DateTime(2026, 12, 16, 14, 0),
        endTime: DateTime(2026, 12, 16, 15, 0),
      );
      final cMove = await provider.executeProductivityCommand(
        'Move my dentist appointment to Friday',
      );
      expect(cMove.succeeded, isTrue);

      // 4. Habits: Create, Pause, Resume
      final cHabit = await provider.executeProductivityCommand(
        'Create a habit for walking 30 minutes daily',
      );
      expect(cHabit.succeeded, isTrue);
      final cPause = await provider.executeProductivityCommand('Pause habit walking');
      expect(cPause.succeeded, isTrue);
      expect(provider.habits.first.isPaused, isTrue);
      final cResume = await provider.executeProductivityCommand('Resume habit walking');
      expect(cResume.succeeded, isTrue);
      expect(provider.habits.first.isPaused, isFalse);

      // 5. Focus: Protect focus time & Focus Session Start
      final cProtect = await provider.executeProductivityCommand(
        'Protect focus time for 50 minutes',
      );
      expect(cProtect.succeeded, isTrue);
      expect(provider.focusSettings.suppressNotifications, isTrue);
      expect(
        provider.events.any((e) => e.title.contains('Deep Work')),
        isTrue,
      );

      // 6. Planning & Local Only Privacy Mode
      await provider.setPrivacyMode(ExecutionPrivacyMode.localOnly);
      final cPlan = await provider.executeProductivityCommand('Plan my week');
      expect(cPlan.succeeded, isTrue);
      expect(provider.lastAiResponse?.providerUsed, contains('Local Only'));

      // 7. Rejects off-topic generic chat
      final cChat = await provider.executeProductivityCommand(
        'Tell me a random joke about penguins',
      );
      expect(cChat.succeeded, isFalse);
      expect(cChat.summary, contains('Koshira Productivity Assistant'));

      provider.dispose();
    });

    test('Focus Mode supports Deep Work, notification suppression, break reminders & task tracking', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      final task = await provider.addFullTodo(
        title: 'Write Architecture Spec',
        priority: TaskPriority.urgent,
        inMyDay: true,
      );

      await provider.setFocusMode(FocusModeType.deepWork, deepWorkMinutes: 50);
      expect(provider.focusSettings.mode, FocusModeType.deepWork);
      expect(provider.focusDurationSeconds, 50 * 60);

      provider.bindTaskToFocus(task);
      provider.toggleFocusTimer();
      expect(provider.isFocusRunning, isTrue);
      expect(provider.isSuppressingNotifications, isTrue);

      await provider.completeFocusedTaskInSession();
      expect(provider.focusTasksCompletedToday, 1);
      expect(provider.todos.firstWhere((t) => t.id == task.id).isCompleted, isTrue);

      await provider.completeCurrentFocusBlock();
      expect(provider.completedFocusSessionsToday, 1);
      expect(provider.focusMinutesToday, 50);
      expect(provider.focusHistory.length, 1);
      expect(provider.breakReminderPending, isTrue);
      expect(provider.focusPhase, FocusPhase.shortBreak);
      expect(
        provider.reminders.any((r) => r.title.contains('Focus Break Reminder')),
        isTrue,
      );
      provider.dispose();
    });
  });

  group('Application Update System & Clean Workspace', () {
    test('compares semantic versions, enforces frequencies, Skip Version & local backup', () async {
      expect(UpdateService.isNewerVersion('3.1.0', '3.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('v3.0.1', '3.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('2.9.9', '3.0.0'), isFalse);

      final mockAssets = [
        {
          'name': 'Koshira-Setup-Windows-arm64.exe',
          'browser_download_url': 'https://example.com/win-arm64.exe',
        },
        {
          'name': 'Koshira-Ubuntu-x64.tar.gz',
          'browser_download_url': 'https://example.com/linux.tar.gz',
        },
        {
          'name': 'Koshira-Android.apk',
          'browser_download_url': 'https://example.com/app.apk',
        },
      ];
      expect(
        UpdateService.pickPlatformAsset(mockAssets, platformHint: 'windows-arm64').name,
        'Koshira-Setup-Windows-arm64.exe',
      );
      expect(
        UpdateService.pickPlatformAsset(mockAssets, platformHint: 'linux-x64').name,
        'Koshira-Ubuntu-x64.tar.gz',
      );
      expect(
        UpdateService.pickPlatformAsset(mockAssets, platformHint: 'android').name,
        'Koshira-Android.apk',
      );

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      expect(provider.todos, isEmpty);
      expect(provider.habits, isEmpty);
      expect(provider.events, isEmpty);
      expect(provider.alarms, isEmpty);

      provider.setDetectedUpdateForTest(
        const AppUpdateInfo(
          latestVersion: '3.1.0',
          releaseUrl: 'https://github.com/siwakotiutsav/koshira/releases/tag/v3.1.0',
          releaseNotes: 'Test release notes',
          hasUpdate: true,
        ),
      );
      expect(provider.shouldShowUpdatePrompt, isTrue);

      await provider.remindUpdateLater();
      expect(provider.shouldShowUpdatePrompt, isFalse);

      await provider.skipUpdateVersion('3.1.0');
      expect(provider.updatePrefs.skippedVersion, '3.1.0');
      expect(UpdateSourceType.values, [UpdateSourceType.githubReleases]);

      await provider.addFullTodo(title: 'Local Privacy Backup Task');
      final exported = provider.exportLocalBackupJson();
      provider.dispose();

      SharedPreferences.setMockInitialValues({});
      final restored = AuraProvider();
      await restored.initialize(fetchLiveWeather: false, skipWelcome: true);
      final ok = await restored.importLocalBackupJson(exported);
      expect(ok, isTrue);
      expect(
        restored.todos.any((t) => t.title == 'Local Privacy Backup Task'),
        isTrue,
      );
      restored.dispose();
    });
  });

  group('Koshira End-to-End Widget Tests', () {
    testWidgets('walks through 7-slide Interactive Product Tour and 8-step Setup Wizard', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const AuraDayApp(useGoogleFonts: false, fetchLiveWeather: false),
      );
      await tester.pumpAndSettle();

      const tourTitles = [
        'Koshira Overview',
        'Calendar Integration',
        'Task Management',
        'Habits and Reminders',
        'AI Assistant',
        'Briefings & Deep Focus',
        'Getting Started',
      ];
      for (var i = 0; i < tourTitles.length; i++) {
        expect(find.text(tourTitles[i]), findsOneWidget);
        expect(find.text('${i + 1} / 7'), findsOneWidget);
        if (i < tourTitles.length - 1) {
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
        }
      }

      await tester.tap(find.text('Continue to Setup'));
      await tester.pumpAndSettle();

      expect(find.text('Step 1 of 8'), findsOneWidget);
      expect(find.text('Welcome to Koshira'), findsOneWidget);

      await tester.tap(find.text('Skip Setup'));
      await tester.pumpAndSettle();
      expect(find.text('View Morning Briefing'), findsOneWidget);
      final dashScrollable = find
          .descendant(
            of: find.byType(DashboardScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Your workspace is clean and ready'),
        250,
        scrollable: dashScrollable,
      );
      expect(find.text('Your workspace is clean and ready'), findsOneWidget);
    });

    testWidgets('navigates all 7 tabs, Productivity Assistant, Briefings, Reminders & Settings', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const AuraDayApp(
          useGoogleFonts: false,
          fetchLiveWeather: false,
          skipWelcome: true,
        ),
      );
      await tester.pumpAndSettle();

      // 1. My Day + Reminders Notification Center
      expect(find.text('View Morning Briefing'), findsOneWidget);
      await tester.tap(find.byTooltip('Reminders & Notification Center'));
      await tester.pumpAndSettle();
      expect(find.text('Reminders & Notification Center'), findsOneWidget);
      expect(find.text('Focus Session Start'), findsOneWidget);
      expect(find.text('Daily Planning'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. To-Do + Smart To-Do Wizard
      await tester.tap(find.text('To-Do').last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('To-Do Wizard'));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 · What do you want to accomplish?'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 3. Calendar + Calendar Setup Wizard
      await tester.tap(find.text('Calendar').last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Wizard').last);
      await tester.pumpAndSettle();
      expect(find.text('Calendar Setup Wizard'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 4. Morning Briefing & Alarms (no Voice Studio)
      await tester.tap(find.text('Briefing').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Send Briefing Notification'), findsOneWidget);
      expect(find.textContaining('Voice Studio'), findsNothing);

      // 5. Koshira Productivity Assistant (text-only, action-first, no voice)
      await tester.tap(find.text('AI').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Koshira Productivity Assistant'), findsOneWidget);
      expect(find.textContaining('Voice Mode'), findsNothing);
      await tester.tap(find.text('AI Settings'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('AI Provider & Model Settings'), findsOneWidget);

      // Open Global Floating Koshira Productivity Assistant Sheet
      await tester.tap(find.byTooltip('Koshira Productivity Assistant'));
      await tester.pumpAndSettle();
      expect(find.text('Quick Productivity Commands'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 6. Focus & Habits
      await tester.tap(find.text('Focus').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Focus & Habits'), findsOneWidget);

      // 7. Settings & Minimal Permissions (zero AuraDay, zero Voice, zero Google Client ID input)
      await tester.tap(find.text('Sync').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Sync & Purple Theme Studio'), findsOneWidget);
      expect(find.textContaining('Google OAuth Client ID'), findsNothing);
      expect(find.textContaining('Voice & Privacy Studio'), findsNothing);
      expect(find.textContaining('AuraDay'), findsNothing);

      final settingsScrollable = find
          .descendant(
            of: find.byType(SettingsSyncScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Minimal Permissions Policy'),
        250,
        scrollable: settingsScrollable,
      );
      expect(find.text('Minimal Permissions Policy'), findsOneWidget);

      await tester.ensureVisible(find.text('About Koshira'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('About Koshira'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Todo & AI Companion'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });
  });
}
