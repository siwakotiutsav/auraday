import 'package:auraday/main.dart';
import 'package:auraday/models/models.dart';
import 'package:auraday/screens/ai_assistant_screen.dart';
import 'package:auraday/screens/ai_voice_preferences_screen.dart';
import 'package:auraday/screens/dashboard_screen.dart';
import 'package:auraday/screens/focus_habits_screen.dart';
import 'package:auraday/screens/settings_sync_screen.dart';
import 'package:auraday/services/gemini_chat_service.dart';
import 'package:auraday/services/google_cloud_sync_service.dart';
import 'package:auraday/services/ics_import_service.dart';
import 'package:auraday/services/koshira_voice_service.dart';
import 'package:auraday/services/morning_briefing_service.dart';
import 'package:auraday/services/natural_language_parser.dart';
import 'package:auraday/services/offline_asr_service.dart';
import 'package:auraday/services/productivity_command_engine.dart';
import 'package:auraday/services/reminder_service.dart';
import 'package:auraday/services/update_service.dart';
import 'package:auraday/services/wake_word_service_io.dart';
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

      // 7. Routes general-purpose prompts to Gemini instead of refusing them
      final cChat = await provider.executeProductivityCommand(
        'Explain quantum mechanics',
      );
      expect(cChat.summary, isNot(contains('not general chat')));
      expect(cChat.summary, contains('Gemini'));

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

  group('Koshira v4.1.4 End-to-End Widget Tests', () {
    testWidgets('verifies single-scrolling Focus dashboard, built-in Kokoro 3-option Voice Settings, AI flow & Detox overlays', (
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

      // Navigate to Focus tab: single scrolling page (NO segmented sub-tabs)
      // Focus Sessions → Research Mode → Detox Mode → Statistics → History
      await tester.tap(find.text('Focus').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Focus Sessions'), findsOneWidget);

      final focusScrollable = find
          .descendant(
            of: find.byType(FocusHabitsScreen),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;

      // Start Focus Session -> enters Fullscreen Focus Experience -> Minimize -> Floating Timer Bubble appears
      await tester.scrollUntilVisible(
        find.text('Start Focus Session'),
        220,
        scrollable: focusScrollable,
      );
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
      await tester.ensureVisible(find.text('Pause'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Pause'));
      await tester.pump(const Duration(milliseconds: 200));

      // Scroll naturally down to Research Mode (underneath Focus Sessions)
      await tester.scrollUntilVisible(
        find.text('Research Mode'),
        260,
        scrollable: focusScrollable,
      );
      expect(find.text('Research Mode'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Start Research Session'),
        260,
        scrollable: focusScrollable,
      );
      expect(find.text('Start Research Session'), findsOneWidget);
      expect(find.text('Create Research Task'), findsOneWidget);

      // Scroll naturally down to Detox Mode (below Research Mode) & test Overlay
      await tester.scrollUntilVisible(
        find.text('Detox Mode'),
        260,
        scrollable: focusScrollable,
      );
      expect(find.text('Detox Mode'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Configure Blocking'),
        260,
        scrollable: focusScrollable,
      );
      expect(find.text('Configure Blocking'), findsOneWidget);

      // Preview Soft Block Overlay from Detox section header
      await tester.scrollUntilVisible(
        find.text('Preview Overlay'),
        -220,
        scrollable: focusScrollable,
      );
      await tester.ensureVisible(find.text('Preview Overlay'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Preview Overlay'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Detox Mode Active'), findsOneWidget);
      expect(find.text('SOFT BLOCK MODE'), findsOneWidget);
      expect(find.text('Return to My Goal'), findsOneWidget);
      await tester.tap(find.text('Return to My Goal'));
      await tester.pump(const Duration(milliseconds: 250));

      // Scroll naturally down to Statistics & History
      await tester.scrollUntilVisible(
        find.text('Statistics'),
        280,
        scrollable: focusScrollable,
      );
      expect(find.text('Statistics'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('History'),
        280,
        scrollable: focusScrollable,
      );
      expect(find.text('History'), findsOneWidget);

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

      // Verify built-in 3-option Voice Type radio selector (no download prompt)
      // and on-demand Microphone permission prompt
      await tester.tap(find.text('Voice & Wake Word Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Voice Type'), findsOneWidget);
      expect(find.text('Device/System Voice (Default)'), findsOneWidget);
      expect(find.text('Koshira Female Voice (af_heart)'), findsOneWidget);
      expect(find.text('Koshira Male Voice (am_michael)'), findsOneWidget);

      // Switch immediately to Koshira Female Voice (af_heart) with zero download dialog
      await tester.tap(find.text('Koshira Female Voice (af_heart)'));
      await tester.pumpAndSettle();
      expect(find.text('Install Offline Natural Voice'), findsNothing);

      // Switch back to Device/System Voice (Default)
      await tester.tap(find.text('Device/System Voice (Default)'));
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
        find.text('Enable Offline Wake Phrase (Sherpa-ONNX KWS)'),
        220,
        scrollable: voiceScrollable,
      );
      await tester.ensureVisible(
        find.text('Enable Offline Wake Phrase (Sherpa-ONNX KWS)'),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Microphone is not requested automatically'),
        findsOneWidget,
      );
      await tester.tap(
        find.text('Enable Offline Wake Phrase (Sherpa-ONNX KWS)'),
      );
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

    test('v4.1.6 SpeechManager enforces strict voice routing (zero silent Device fallback), persistence & lifecycle',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // Scenario 1: Device Voice is default & Kokoro is NEVER initialized
      expect(provider.voicePrefs.voiceType, KoshiraVoiceType.deviceSystem);
      expect(provider.voiceService.kokoro.isEngineLoaded, isFalse);
      expect(provider.kokoroReadiness, KokoroReadinessState.idle);

      // Verify exact Kokoro speaker IDs
      expect(KokoroVoicePack.afHeart.speakerId, 3);
      expect(KokoroVoicePack.amMichael.speakerId, 16);

      // Scenario 2 & 13: Female Kokoro selected — when model fails in test harness,
      // MUST surface SpeechErrorState and NEVER silently fall back to Device Voice!
      await provider.setVoiceType(KoshiraVoiceType.koshiraFemaleAfHeart);
      expect(
        provider.voicePrefs.activeVoiceSummary,
        'Koshira Female — Kokoro (af_heart)',
      );
      await provider.speakText('Detox Mode active. Stay focused.');
      expect(provider.voiceService.lastUsedEngine, contains('Kokoro TTS'));
      expect(provider.voiceService.usedFallbackOnLastSpeech, isFalse);
      expect(provider.lastSpeechError, isNotNull);
      expect(provider.lastSpeechError!.voiceType,
          KoshiraVoiceType.koshiraFemaleAfHeart);

      // Scenario 3 & 4: Male Kokoro selected & persists permanently across app restart
      await provider.setVoiceType(KoshiraVoiceType.koshiraMaleAmMichael);
      expect(
        provider.voicePrefs.activeVoiceSummary,
        'Koshira Male — Kokoro (am_michael)',
      );
      // Scenario 5: Minimized / lifecycle & memory pressure handling
      await provider.handleAppLifecycleState(AppLifecycleState.paused);
      await provider.handleMemoryPressure();
      expect(provider.voiceService.kokoro.isEngineLoaded, isFalse);
      provider.dispose();

      // Restart app -> selection remembered permanently
      final restarted = AuraProvider();
      await restarted.initialize(fetchLiveWeather: false, skipWelcome: true);
      expect(
        restarted.voicePrefs.voiceType,
        KoshiraVoiceType.koshiraMaleAmMichael,
      );
      // Scenario 6: Morning briefing respects selected Kokoro voice (no silent Device fallback)
      await restarted.speakMorningBriefing();
      expect(restarted.voiceService.lastUsedEngine, contains('Kokoro TTS'));
      expect(restarted.lastSpeechError, isNotNull);

      // User explicitly switches to Device Voice via error action -> clears error
      await restarted.switchToDeviceVoiceAndRetry();
      expect(restarted.voicePrefs.voiceType, KoshiraVoiceType.deviceSystem);
      expect(restarted.lastSpeechError, isNull);
      restarted.dispose();
    });

    test('v4.1.6 SpeechManager queue/pause/cancel, Sherpa-ONNX ASR/KWS helpers & General Gemini + Confirmation Gate',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // Scenario 14: Multiple queued speech requests & playback controls
      await provider.speakText('First update', enqueue: true);
      await provider.speakText('Second update', enqueue: true);
      await provider.pauseSpeaking();
      await provider.resumeSpeaking();
      await provider.cancelAllSpeech();
      expect(provider.isSpeaking, isFalse);
      expect(provider.queuedSpeechCount, 0);

      // Scenario 7 & 12: Offline Sherpa-ONNX transcript normalization & editable confirmation
      expect(
        OfflineAsrService.normalizeTranscript(
          'HEY QUSHURA REVIEW PHYSICS NOTES TO MORROW',
        ),
        'Hey Koshira review physics notes tomorrow',
      );

      // Scenario 9: Offline Sherpa-ONNX KWS BPE keyword encoding (zero spaces in @Label!)
      const sampleVocab = {
        '\u2581HE',
        'Y',
        '\u2581K',
        'O',
        'SH',
        'IR',
        'A',
        '\u2581CO',
        'ER',
        'AS',
        'H',
        'I',
        'RA',
        '\u2581Q',
        'U',
        '\u2581N',
        'V',
      };
      final kwContent = WakeWordService.buildKeywordsFileContent(
        wakePhrase: 'Hey Koshira',
        assistantName: 'Koshira',
        vocab: sampleVocab,
      );
      expect(kwContent, contains('@Hey_Koshira'));
      expect(kwContent.contains('@Hey Koshira'), isFalse);

      // Echo suppression during speech playback
      provider.wakeWordService.setSuppressed(true);
      expect(provider.wakeWordService.isSuppressed, isTrue);
      provider.wakeWordService.setSuppressed(false);
      expect(provider.wakeWordService.isSuppressed, isFalse);

      // Scenario 8 & 10: General-purpose Gemini unrestricted routing + scoped minimal privacy
      expect(
        GeminiChatService.promptNeedsWorkspaceContext('Explain quantum mechanics'),
        isFalse,
      );
      expect(
        GeminiChatService.promptNeedsWorkspaceContext('Plan my week and summarize my tasks'),
        isTrue,
      );
      expect(GeminiChatService.functionDeclarations.length, greaterThanOrEqualTo(24));

      // Sending a general question without API key returns clean guidance (NOT productivity-only refusal!)
      final genReply = await provider.sendAssistantMessage('Explain quantum mechanics');
      expect(genReply.text, isNot(contains('not general chat')));
      expect(genReply.text, contains('API key'));

      // Scenario 8 (Safety Confirmation Gate): "Delete all my tasks" MUST ask first!
      await provider.addFullTodo(title: 'Physics homework');
      await provider.addFullTodo(title: 'Lab report');
      expect(provider.todos.length, 2);

      final delPrompt = await provider.sendAssistantMessage('Delete all my tasks');
      expect(delPrompt.text, contains('Are you sure'));
      expect(provider.pendingAiAction, isNotNull);
      expect(provider.pendingAiAction!.toolName, 'delete_all_tasks');
      // Still 2 tasks until user explicitly confirms!
      expect(provider.todos.length, 2);

      // Cancel preserves all tasks
      provider.cancelPendingAiAction();
      expect(provider.pendingAiAction, isNull);
      expect(provider.todos.length, 2);

      // Ask again and Confirm -> deletes tasks cleanly
      await provider.sendAssistantMessage('Delete all my tasks');
      await provider.confirmPendingAiAction();
      expect(provider.pendingAiAction, isNull);
      expect(provider.todos, isEmpty);

      // Scenario 11: Microphone permission stays OFF until explicitly requested
      expect(provider.permissions.microphoneEnabled, isFalse);
      expect(provider.isWakeWordListening, isFalse);

      provider.dispose();
    });
  });
}
