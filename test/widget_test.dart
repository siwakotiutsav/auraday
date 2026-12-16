import 'package:auraday/main.dart';
import 'package:auraday/models/models.dart';
import 'package:auraday/screens/ai_assistant_screen.dart';
import 'package:auraday/screens/ai_voice_preferences_screen.dart';
import 'package:auraday/screens/dashboard_screen.dart';
import 'package:auraday/screens/focus_habits_screen.dart';
import 'package:auraday/screens/settings_sync_screen.dart';
import 'package:auraday/services/google_cloud_sync_service.dart';
import 'package:auraday/services/ics_import_service.dart';
import 'package:auraday/services/koshira_voice_service.dart';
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

  group('Simplified 2-Voice System, Optional Wake Word & Persistent AI FAB', () {
    test('ranks neural/enhanced voices above legacy voices for Best Female and Best Male', () {
      final voices = [
        {'name': 'Microsoft Zira Desktop', 'locale': 'en-US'},
        {'name': 'Microsoft Aria Online (Natural)', 'locale': 'en-US'},
        {'name': 'Microsoft David Desktop', 'locale': 'en-US'},
        {'name': 'Microsoft Andrew Online (Natural)', 'locale': 'en-US'},
      ];

      final bestFemale = KoshiraVoiceService.pickBestVoice(
        voices,
        KoshiraVoiceChoice.bestFemale,
      );
      final bestMale = KoshiraVoiceService.pickBestVoice(
        voices,
        KoshiraVoiceChoice.bestMale,
      );

      expect(bestFemale?['name'], 'Microsoft Aria Online (Natural)');
      expect(bestMale?['name'], 'Microsoft Andrew Online (Natural)');
      expect(KoshiraVoiceChoice.values.length, 2);
    });

    test('supports optional wake phrase (Hey Koshira + custom assistant name) & Research/Detox mode persistence', () async {
      const defaults = KoshiraVoiceSettings();
      expect(defaults.wakeWordEnabled, isFalse);
      expect(defaults.assistantName, 'Koshira');
      expect(defaults.wakePhrase, 'Hey Koshira');

      final hit = KoshiraVoiceService.detectWakePhrase(
        'Hey Koshira, plan my week',
        defaults,
      );
      expect(hit.matched, isTrue);
      expect(hit.commandText, 'plan my week');

      final customSettings = defaults.copyWith(
        wakeWordEnabled: true,
        assistantName: 'Nova',
        wakePhrase: 'Hello Nova',
      );
      final customHit = KoshiraVoiceService.detectWakePhrase(
        'Hello Nova, review my day',
        customSettings,
      );
      expect(customHit.matched, isTrue);
      expect(customHit.commandText, 'review my day');

      // Research Mode & Detox Mode state + persistence
      final p1 = AuraProvider();
      await p1.initialize(fetchLiveWeather: false, skipWelcome: true);
      await p1.setResearchProject('Quantum Optics Thesis');
      await p1.createResearchTask('Draft methodology section');
      expect(p1.researchTasksRemainingCount, 1);
      await p1.startResearchFocusSession(minutes: 50);
      expect(p1.researchMode.researchStreakDays, 1);
      expect(p1.isFocusRunning, isTrue);

      await p1.updateDetoxConfig(
        blockedApps: ['Instagram', 'Discord'],
        blockedWebsites: ['reddit.com', 'youtube.com'],
        focusGoal: 'Finish thesis draft',
        durationMinutes: 60,
      );
      await p1.startDetoxSession();
      expect(p1.detoxMode.status, DetoxStatus.active);
      expect(p1.detoxMode.blockedApps.length, 2);
      expect(p1.detoxMode.blockedWebsites.length, 2);
      await p1.pauseDetoxSession();
      expect(p1.detoxMode.status, DetoxStatus.paused);
      await p1.resumeDetoxSession();
      expect(p1.detoxMode.status, DetoxStatus.active);
      await p1.stopDetoxSession(completed: true);
      expect(p1.detoxMode.status, DetoxStatus.inactive);
      expect(p1.detoxMode.totalCompletedSessions, 1);
      expect(p1.detoxMode.totalDetoxMinutes, 60);
      p1.dispose();

      final p2 = AuraProvider();
      await p2.initialize(fetchLiveWeather: false, skipWelcome: true);
      expect(p2.researchMode.currentProject, 'Quantum Optics Thesis');
      expect(p2.detoxMode.totalCompletedSessions, 1);
      expect(p2.detoxMode.blockedWebsites, contains('reddit.com'));
      p2.dispose();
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

  group('Koshira Productivity Assistant (Direct Actions, Local NPU & Focus Mode)', () {
    test('executes Tasks, Calendar, Habits, Reminders, Focus & Planning actions directly', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // Verify all 5 AI providers exist including Local NPU
      expect(AiProviderType.values, contains(AiProviderType.localNpu));
      expect(AiProviderType.localNpu.isLocalOffline, isTrue);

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

      final cPrio = await provider.executeProductivityCommand(
        'Prioritize final physics lab report as urgent',
      );
      expect(cPrio.succeeded, isTrue);

      final cComplete = await provider.executeProductivityCommand(
        'Mark final physics lab report complete',
      );
      expect(cComplete.succeeded, isTrue);

      // 2. Reminders: Create, Modify & Complete
      final cRem = await provider.executeProductivityCommand(
        'Remind me to submit lab grading tomorrow 9 AM',
      );
      expect(cRem.succeeded, isTrue);

      final cModRem = await provider.executeProductivityCommand(
        'Modify reminder submit lab grading tomorrow 11 AM',
      );
      expect(cModRem.succeeded, isTrue);

      final cDoneRem = await provider.executeProductivityCommand(
        'Complete reminder submit lab grading',
      );
      expect(cDoneRem.succeeded, isTrue);
      expect(
        provider.reminders.firstWhere((r) => r.title.contains('submit lab grading')).isCompleted,
        isTrue,
      );

      // 3. Review my day & Wake phrase execution
      await provider.updateVoicePrefs(
        provider.voicePrefs.copyWith(wakeWordEnabled: true),
      );
      final cReview = await provider.executeProductivityCommand(
        'Hey Koshira, review my day',
        requireWakePhrase: true,
      );
      expect(cReview.succeeded, isTrue);
      expect(cReview.summary, contains('Weather:'));

      // 4. Calendar: Create & Move
      await provider.addCalendarEvent(
        title: 'Dentist Appointment',
        startTime: DateTime(2026, 12, 16, 14, 0),
        endTime: DateTime(2026, 12, 16, 15, 0),
      );
      final cMove = await provider.executeProductivityCommand(
        'Move my dentist appointment to Friday',
      );
      expect(cMove.succeeded, isTrue);

      // 5. Habits: Create, Pause, Resume
      final cHabit = await provider.executeProductivityCommand(
        'Create a habit for walking 30 minutes daily',
      );
      expect(cHabit.succeeded, isTrue);
      await provider.executeProductivityCommand('Pause habit walking');
      expect(provider.habits.first.isPaused, isTrue);
      await provider.executeProductivityCommand('Resume habit walking');
      expect(provider.habits.first.isPaused, isFalse);

      // 6. Focus: Protect focus time
      final cProtect = await provider.executeProductivityCommand(
        'Protect focus time for 50 minutes',
      );
      expect(cProtect.succeeded, isTrue);
      expect(provider.focusSettings.suppressNotifications, isTrue);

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

      await provider.completeCurrentFocusBlock();
      expect(provider.completedFocusSessionsToday, 1);
      expect(provider.focusMinutesToday, 50);
      expect(provider.breakReminderPending, isTrue);
      provider.dispose();
    });
  });

  group('Application Update System & Clean Workspace', () {
    test('compares semantic versions, enforces frequencies, Skip Version & local backup', () async {
      expect(UpdateService.isNewerVersion('4.1.0', '4.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('v4.0.1', '4.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('3.9.9', '4.0.0'), isFalse);

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      expect(provider.todos, isEmpty);
      expect(provider.habits, isEmpty);
      expect(provider.events, isEmpty);
      expect(provider.alarms, isEmpty);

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

  group('Koshira v4.1.3 End-to-End Widget Tests', () {
    testWidgets('verifies v4.1.2 UI fixes, AI input-first flow, Focus/Research/Detox workspace, fullscreen & Detox overlays', (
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

      // Verify clean navigation: My Day, To-Do, Calendar, AI, Focus, Settings
      expect(find.text('My Day'), findsWidgets);
      expect(find.text('To-Do'), findsWidgets);
      expect(find.text('Calendar'), findsWidgets);
      expect(find.text('AI'), findsWidgets);
      expect(find.text('Focus'), findsWidgets);
      expect(find.text('Settings'), findsWidgets);
      expect(find.byKey(const ValueKey('draggable_ai_fab_orb')), findsNothing);

      // Verify Research & Detox are NOT on Home anymore
      expect(find.text('Research Mode Summary'), findsNothing);
      expect(find.text('Detox Mode Summary'), findsNothing);

      final homeScrollable = find
          .descendant(
            of: find.byType(DashboardScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      const expectedHomeSections = [
        "Today's Overview",
        'Upcoming Tasks',
        'Calendar Overview',
        'Habits',
        'Quick Actions',
        'Morning Briefing Summary',
      ];
      for (final section in expectedHomeSections) {
        await tester.scrollUntilVisible(
          find.text(section),
          280,
          scrollable: homeScrollable,
        );
        expect(find.text(section), findsWidgets);
      }

      // Navigate to To-Do tab and verify clean title + separate action row
      await tester.tap(find.text('To-Do').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('To-Do Wizard'), findsOneWidget);
      expect(find.text('New List'), findsOneWidget);

      // Navigate to Calendar tab and verify Calendar title + Sync/Wizards/Add Event row + Month/Week toggle
      await tester.tap(find.text('Calendar').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Sync'), findsOneWidget);
      expect(find.text('Wizards'), findsOneWidget);
      expect(find.text('Add Event'), findsOneWidget);
      expect(find.text('Month'), findsOneWidget);
      expect(find.text('Week'), findsOneWidget);
      await tester.tap(find.text('Week'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Month'));
      await tester.pump(const Duration(milliseconds: 200));

      // Navigate to AI tab: opens cleanly to "Ask Koshira..." + 5 Suggested Actions;
      // Executive Actions appear only AFTER interaction
      await tester.tap(find.text('AI').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Ask Koshira...'), findsOneWidget);
      expect(find.text('Suggested Actions'), findsOneWidget);
      expect(find.text('Plan my week'), findsOneWidget);
      expect(find.text('Review my day'), findsOneWidget);
      expect(find.text('Create reminder'), findsOneWidget);
      expect(find.text('Create research task'), findsOneWidget);
      expect(find.text('Start focus session'), findsOneWidget);
      expect(find.text('Koshira Executive Actions'), findsNothing);

      // Interact with a Suggested Action -> Executive Actions appear below the response
      await tester.tap(find.text('Review my day'));
      await tester.pumpAndSettle();
      final aiScrollable = find
          .descendant(
            of: find.byType(AiAssistantScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Koshira Executive Actions'),
        260,
        scrollable: aiScrollable,
      );
      expect(find.text('Koshira Executive Actions'), findsOneWidget);

      // Navigate to Focus tab: verify Focus Sessions · Research Mode · Detox Mode · Statistics
      await tester.tap(find.text('Focus').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Focus Sessions'), findsOneWidget);
      expect(find.text('Research Mode'), findsOneWidget);
      expect(find.text('Detox Mode'), findsOneWidget);
      expect(find.text('Statistics'), findsOneWidget);

      // Start Focus Session -> enters Fullscreen Focus Experience -> Minimize -> Floating Timer Bubble appears
      await tester.ensureVisible(find.text('Start Focus Session'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Start Focus Session'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Minimize'), findsOneWidget);
      await tester.tap(find.text('Minimize'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        find.byKey(const ValueKey('floating_session_timer_bubble')),
        findsOneWidget,
      );
      // Pause timer so pumpAndSettle completes cleanly later
      await tester.ensureVisible(find.text('Pause'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Pause'));
      await tester.pump(const Duration(milliseconds: 200));

      // Switch to Research Mode inside Focus tab
      await tester.ensureVisible(find.text('Research Mode'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Research Mode'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('ACTIVE RESEARCH PROJECT'), findsOneWidget);
      expect(find.text('Start Research Session'), findsOneWidget);

      // Switch to Detox Mode inside Focus tab and test Soft Block + Hard Block Enforcement Overlays
      await tester.tap(find.text('Detox Mode'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Soft Block Mode'), findsWidgets);
      expect(find.text('Hard Block Mode'), findsOneWidget);

      // Preview Soft Block Overlay (10s countdown + motivational message)
      await tester.ensureVisible(find.text('Preview Block Overlay'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Preview Block Overlay'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Detox Mode Active'), findsOneWidget);
      expect(find.text('SOFT BLOCK MODE'), findsOneWidget);
      expect(find.text('Return to My Goal'), findsOneWidget);
      await tester.tap(find.text('Return to My Goal'));
      await tester.pump(const Duration(milliseconds: 250));

      // Switch to Hard Block Mode and verify fullscreen lock (no Continue Anyway)
      final focusScrollable = find
          .descendant(
            of: find.byType(FocusHabitsScreen),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Hard Block Mode'),
        180,
        scrollable: focusScrollable,
      );
      await tester.tap(find.text('Hard Block Mode'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.scrollUntilVisible(
        find.text('Preview Block Overlay'),
        -220,
        scrollable: focusScrollable,
      );
      await tester.tap(find.text('Preview Block Overlay'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('HARD BLOCK MODE'), findsOneWidget);
      expect(find.textContaining('You committed to this focus session'),
          findsOneWidget);
      expect(find.text('Continue Anyway'), findsNothing);
      await tester.tap(find.text('Return to My Goal'));
      await tester.pump(const Duration(milliseconds: 250));

      // Switch to Statistics inside Focus tab
      await tester.ensureVisible(find.text('Statistics'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Statistics'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Focus History'), findsOneWidget);
      final statsScrollable = find
          .descendant(
            of: find.byType(FocusHabitsScreen),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Research History'),
        200,
        scrollable: statsScrollable,
      );
      expect(find.text('Research History'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Detox History'),
        200,
        scrollable: statsScrollable,
      );
      expect(find.text('Detox History'), findsOneWidget);

      // Navigate to Settings tab and verify centralized preferences
      await tester.tap(find.text('Settings').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Settings & Preferences'), findsOneWidget);
      expect(find.text('Morning Briefing & Alarm Settings'), findsOneWidget);
      expect(find.text('AI Preferences'), findsOneWidget);
      expect(find.text('Voice & Wake Word Settings'), findsOneWidget);
      expect(find.text('Notification & Reminder Preferences'), findsOneWidget);
      expect(find.textContaining('Google OAuth Client ID'), findsNothing);
      expect(find.textContaining('AuraDay'), findsNothing);

      // Verify Voice Mode (Online default + Offline Natural Voice single-voice prompt)
      // and on-demand Microphone permission prompt
      await tester.tap(find.text('Voice & Wake Word Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Voice Mode'), findsOneWidget);
      expect(find.text('Online Voice'), findsOneWidget);
      expect(find.text('Offline Natural Voice'), findsOneWidget);
      await tester.tap(find.text('Offline Natural Voice'));
      await tester.pumpAndSettle();
      expect(find.text('Install Offline Natural Voice'), findsOneWidget);
      expect(find.text('Female — af_heart'), findsOneWidget);
      expect(find.text('Male — am_michael'), findsOneWidget);
      await tester.tap(find.text('Keep Online Voice'));
      await tester.pumpAndSettle();
      final voiceScrollable = find
          .descendant(
            of: find.byType(VoicePreferencesScreen),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Enable Wake Phrase Activation'),
        220,
        scrollable: voiceScrollable,
      );
      await tester.ensureVisible(find.text('Enable Wake Phrase Activation'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Microphone is not requested automatically'),
        findsOneWidget,
      );
      await tester.tap(find.text('Enable Wake Phrase Activation'));
      await tester.pumpAndSettle();
      expect(find.text('Allow Microphone Access?'), findsOneWidget);
      await tester.tap(find.text('Not Now'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Microphone is not requested automatically'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Scroll to About Koshira in Settings
      final settingsScrollable = find
          .descendant(
            of: find.byType(SettingsSyncScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('About Koshira'),
        250,
        scrollable: settingsScrollable,
      );
      await tester.tap(find.text('About Koshira'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Todo & AI Companion'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });

    test('Voice wake-phrase commands work cleanly (create task, plan week, mark task complete)',
        () async {
      SharedPreferences.setMockInitialValues({});
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await provider.updateVoicePrefs(
        provider.voicePrefs.copyWith(wakeWordEnabled: true),
      );

      final c1 = await provider.executeProductivityCommand(
        'Hey Koshira, create a task.',
        requireWakePhrase: true,
      );
      expect(c1.succeeded, isTrue);
      expect(provider.todos, isNotEmpty);

      final c2 = await provider.executeProductivityCommand(
        'Hey Koshira, plan my week.',
        requireWakePhrase: true,
      );
      expect(c2.succeeded, isTrue);

      final c3 = await provider.executeProductivityCommand(
        'Hey Koshira, mark task complete.',
        requireWakePhrase: true,
      );
      expect(c3.succeeded, isTrue);
      expect(provider.todos.first.isCompleted, isTrue);
      provider.dispose();
    });

    test('AI Executive Assistant handles Research actions and executive prompts',
        () async {
      SharedPreferences.setMockInitialValues({});
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // On first launch, microphone permission is strictly OFF
      expect(provider.permissions.microphoneEnabled, isFalse);
      expect(provider.permissions.notificationsEnabled, isTrue);
      expect(provider.permissions.remindersEnabled, isTrue);
      expect(provider.permissions.alarmsEnabled, isTrue);

      // Research: Create research task
      final rTask = await provider.executeProductivityCommand(
        'Create a research task to review transformer attention papers',
      );
      expect(rTask.succeeded, isTrue);
      expect(rTask.actionCategory, 'Research');
      expect(provider.researchTasksRemainingCount, 1);

      // Research: Plan research milestones
      final rMilestones = await provider.executeProductivityCommand(
        'Plan research milestones for Quantum Spectroscopy Paper',
      );
      expect(rMilestones.succeeded, isTrue);
      expect(rMilestones.actionCategory, 'Research');
      expect(provider.researchMode.currentProject, 'Quantum Spectroscopy Paper');
      expect(provider.researchTasksRemainingCount, 5);

      // Research: Track research progress
      final rProgress = await provider.executeProductivityCommand(
        'Track research progress',
      );
      expect(rProgress.succeeded, isTrue);
      expect(rProgress.summary, contains('Quantum Spectroscopy Paper'));
      expect(rProgress.summary, contains('5 remaining'));

      // Executive prompts
      final topPrio = await provider.executeProductivityCommand(
        "What's my top priority today?",
      );
      expect(topPrio.succeeded, isTrue);

      final moveThis = await provider.executeProductivityCommand(
        'Move this task to Friday.',
      );
      expect(moveThis.succeeded, isTrue);
      expect(moveThis.actionCategory, 'Tasks');

      final remTmr = await provider.executeProductivityCommand(
        'Create a reminder for tomorrow.',
      );
      expect(remTmr.succeeded, isTrue);
      expect(remTmr.actionCategory, 'Reminders');

      final study = await provider.executeProductivityCommand(
        'Build a study plan.',
      );
      expect(study.succeeded, isTrue);

      final focus = await provider.executeProductivityCommand(
        'Create a focus session.',
      );
      expect(focus.succeeded, isTrue);
      expect(focus.actionCategory, 'Focus');

      final sched = await provider.executeProductivityCommand(
        'Suggest scheduling',
      );
      expect(sched.succeeded, isTrue);
      expect(sched.actionCategory, 'Calendar');
      provider.dispose();
    });

    test('Kokoro Offline Natural Voice installs single voice (af_heart or am_michael), replaces cleanly & falls back to system voice',
        () async {
      SharedPreferences.setMockInitialValues({});
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // Default mode is Online Voice with no Kokoro engine bundled
      expect(provider.voicePrefs.voiceMode, KoshiraVoiceMode.onlineSystem);
      expect(provider.voicePrefs.kokoroEngineInstalled, isFalse);
      expect(provider.voicePrefs.installedKokoroVoice, isNull);

      // Install single voice: Female af_heart
      final r1 = await provider.installKokoroVoicePack(
        KokoroVoicePack.afHeart,
        simulateForTesting: true,
      );
      expect(r1.success, isTrue);
      expect(provider.voicePrefs.voiceMode, KoshiraVoiceMode.offlineKokoro);
      expect(provider.voicePrefs.kokoroEngineInstalled, isTrue);
      expect(provider.voicePrefs.installedKokoroVoice, KokoroVoicePack.afHeart);
      expect(
        await provider.voiceService.kokoro.detectInstalledVoice(),
        KokoroVoicePack.afHeart,
      );

      // Switching to Male am_michael removes af_heart and keeps ONLY am_michael
      final r2 = await provider.installKokoroVoicePack(
        KokoroVoicePack.amMichael,
        simulateForTesting: true,
      );
      expect(r2.success, isTrue);
      expect(provider.voicePrefs.installedKokoroVoice, KokoroVoicePack.amMichael);
      expect(
        await provider.voiceService.kokoro.detectInstalledVoice(),
        KokoroVoicePack.amMichael,
      );

      // Speaking when offline Kokoro CLI is absent falls back seamlessly to system voice
      await provider.speakText('Detox Mode active. Stay focused.');
      expect(provider.voiceService.lastUsedEngine, contains('System Voice'));

      // Uninstalling cleans disk and reverts to Online Voice
      await provider.uninstallKokoroVoicePack();
      expect(provider.voicePrefs.voiceMode, KoshiraVoiceMode.onlineSystem);
      expect(provider.voicePrefs.kokoroEngineInstalled, isFalse);
      expect(provider.voicePrefs.installedKokoroVoice, isNull);
      provider.dispose();
    });
  });
}
