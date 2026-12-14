import 'package:auraday/main.dart';
import 'package:auraday/models/models.dart';
import 'package:auraday/services/calendar_sync_service.dart';
import 'package:auraday/services/google_cloud_sync_service.dart';
import 'package:auraday/services/natural_language_parser.dart';
import 'package:auraday/services/voice_briefing_service.dart';
import 'package:auraday/services/weather_service.dart';
import 'package:auraday/state/aura_provider.dart';
import 'package:auraday/theme/aura_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('NaturalLanguageParser', () {
    test('extracts time, date, priority, list tag & recurrence', () {
      final base = DateTime(2026, 12, 14, 9, 0);
      final parsed = NaturalLanguageParser.parse(
        'Gym tomorrow 7am !high #Health every day',
        now: base,
      );

      expect(parsed.title, 'Gym');
      expect(parsed.dueDate, DateTime(2026, 12, 15, 7, 0));
      expect(parsed.priority, TaskPriority.high);
      expect(parsed.listTag, 'Health');
      expect(parsed.recurrence, RecurrenceRule.daily);
      expect(parsed.inMyDay, isFalse);
    });

    test('parses relative in-N-days and urgent priority', () {
      final base = DateTime(2026, 12, 14, 9, 0);
      final parsed = NaturalLanguageParser.parse(
        'Submit tax forms in 3 days 5:30pm !urgent #Work',
        now: base,
      );

      expect(parsed.title, 'Submit tax forms');
      expect(parsed.dueDate, DateTime(2026, 12, 17, 17, 30));
      expect(parsed.priority, TaskPriority.urgent);
      expect(parsed.listTag, 'Work');
    });
  });

  group('VoiceBriefingService & Weather', () {
    test('composes greeting, weather tip, calendars & todos', () {
      final service = VoiceBriefingService();
      final weather = WeatherService.fallbackWeather(city: 'Austin');
      final demo = CalendarSyncService.buildDemoSyncData(
        now: DateTime(2026, 12, 14, 8, 0),
      );
      final script = service.buildBriefingScript(
        config: const MorningBriefingConfig(greetingName: 'Utsav'),
        weather: weather,
        useFahrenheit: true,
        todayEvents: demo.events.where((e) => e.startTime.day == 14).toList(),
        todayTodos: demo.scheduledTodos,
        now: DateTime(2026, 12, 14, 7, 30),
      );

      expect(script, contains('Good morning, Utsav!'));
      expect(script, contains('Austin'));
      expect(script, contains('umbrella'));
      expect(script, contains('Outlook'));
      expect(script, contains('to-do list'));
    });

    test('temperature unit conversion C -> F works accurately', () {
      final weather = WeatherService.fallbackWeather();
      expect(weather.displayTemp(false), closeTo(19.5, 0.01));
      expect(weather.displayTemp(true), closeTo(67.1, 0.1));
    });
  });

  group('AuraProvider state & persistence', () {
    test('creates wizard tasks with subtasks, ticks steps & blocks calendar', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false);

      final initialEvents = provider.events.length;
      final created = await provider.addFullTodo(
        title: 'Ship AuraDay Release',
        listId: 'work',
        priority: TaskPriority.urgent,
        dueDate: DateTime.now().add(const Duration(hours: 2)),
        stepTitles: ['Step A', 'Step B'],
        alsoCreateCalendarBlock: true,
      );

      expect(created.subTasks.length, 2);
      expect(provider.events.length, initialEvents + 1);

      // Tick both subtasks -> parent auto-completes
      await provider.toggleSubTask(created.id, created.subTasks[0].id);
      await provider.toggleSubTask(created.id, created.subTasks[1].id);
      final updated = provider.todos.firstWhere((t) => t.id == created.id);
      expect(updated.completedSubTaskCount, 2);
      expect(updated.isCompleted, isTrue);

      provider.dispose();
    });

    test('converts calendar event to tracked calendar To-Do & toggles habit streak', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false);

      final firstEvent = provider.events.first;
      await provider.convertEventToTodo(firstEvent);
      expect(
        provider.calendarSyncedTodos.any((t) => t.externalId == firstEvent.id),
        isTrue,
      );

      final habit = provider.habits.first;
      final wasDone = habit.isDoneOn(DateTime.now());
      await provider.toggleHabitToday(habit.id);
      expect(provider.habits.first.isDoneOn(DateTime.now()), !wasDone);

      await provider.setManualAtmosphere(AuraAtmosphere.twilightOrchid);
      expect(provider.activeAtmosphere, AuraAtmosphere.twilightOrchid);
      expect(provider.dynamicAtmosphere, isFalse);

      provider.dispose();
    });

    test('alarm trigger & dismiss lifecycle + Pomodoro timer binding', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false);

      final alarm = provider.alarms.first;
      provider.triggerAlarm(alarm);
      expect(provider.ringingAlarm?.id, alarm.id);

      await provider.dismissRingingAlarm(playBriefing: false);
      expect(provider.ringingAlarm, isNull);

      final task = provider.todos.first;
      provider.bindTaskToFocus(task);
      expect(provider.focusedTask?.id, task.id);
      provider.setFocusPhase(FocusPhase.shortBreak);
      expect(provider.focusDurationSeconds, 5 * 60);

      provider.dispose();
    });
  });

  group('Multi-Device Google Drive Cloud Sync Merge', () {
    test('merges tasks and unions habit streaks across devices without data loss', () {
      final tLocal = TodoItem(
        id: 'local_only',
        title: 'Task created on Windows',
        createdAt: DateTime(2026, 12, 14, 9, 0),
      );
      final tRemote = TodoItem(
        id: 'remote_only',
        title: 'Task created on Android',
        createdAt: DateTime(2026, 12, 14, 10, 0),
      );
      final local = CloudSyncSnapshot(
        updatedAt: DateTime(2026, 12, 14, 9, 30),
        lists: const [],
        todos: [tLocal],
        localEvents: const [],
        alarms: const [],
        habits: const [
          HabitItem(
            id: 'h1',
            title: 'Hydration',
            iconName: 'water',
            completedDates: ['2026-12-12', '2026-12-13'],
          ),
        ],
        briefingConfig: const MorningBriefingConfig(),
        prefs: const {},
      );
      final remote = CloudSyncSnapshot(
        updatedAt: DateTime(2026, 12, 14, 10, 30),
        lists: const [],
        todos: [tRemote],
        localEvents: const [],
        alarms: const [],
        habits: const [
          HabitItem(
            id: 'h1',
            title: 'Hydration',
            iconName: 'water',
            completedDates: ['2026-12-13', '2026-12-14'],
          ),
        ],
        briefingConfig: const MorningBriefingConfig(greetingName: 'Utsav'),
        prefs: const {'themeMode': 'dark'},
      );

      final merged = GoogleCloudSyncService.mergeSnapshots(
        local: local,
        remote: remote,
      );

      expect(merged.todos.length, 2);
      expect(merged.todos.any((t) => t.id == 'local_only'), isTrue);
      expect(merged.todos.any((t) => t.id == 'remote_only'), isTrue);
      expect(
        merged.habits.first.completedDates,
        ['2026-12-12', '2026-12-13', '2026-12-14'],
      );
      expect(merged.briefingConfig.greetingName, 'Utsav');
    });
  });

  group('AuraDay End-to-End Widget Tests', () {
    testWidgets('shows Welcome Gmail Sign-In on first launch and enters app offline', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const AuraDayApp(useGoogleFonts: false, fetchLiveWeather: false),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome to AuraDay'), findsOneWidget);
      expect(find.text('Continue with Google (Gmail)'), findsOneWidget);

      await tester.ensureVisible(find.text('Skip & Continue Offline'));
      await tester.tap(find.text('Skip & Continue Offline'));
      await tester.pumpAndSettle();

      expect(find.text('Play Morning Briefing'), findsOneWidget);
    });

    testWidgets('navigates all 6 tabs, launches To-Do Wizard & simulates wake-up alarm', (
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

      // 1. My Day Dashboard
      expect(find.text('Play Morning Briefing'), findsOneWidget);

      // 2. To-Do screen + open 4-step To-Do Wizard
      await tester.tap(find.text('To-Do').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('To-Do Wizard'), findsOneWidget);

      await tester.tap(find.text('To-Do Wizard'));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 · Choose a To-Do Wizard'), findsOneWidget);

      // Walk through all 4 wizard steps and create plan
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 2 · Goal, Priority & Schedule'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 · Break Into Tickable Subtasks'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 4 · Ready to Launch'), findsOneWidget);

      await tester.tap(find.text('Create Wizard Plan'));
      await tester.pumpAndSettle();
      expect(find.text('Project Kickoff'), findsWidgets);

      // 3. Unified Calendar
      await tester.tap(find.text('Calendar').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Unified Calendar'), findsOneWidget);

      // 4. Smart Alarm & Morning Briefing + Simulate Wake-Up Alarm Overlay
      await tester.tap(find.text('Briefing').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Test Morning Briefing'), findsOneWidget);

      await tester.tap(find.text('Simulate Wake-Up Alarm'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Wake-Up Math Challenge'), findsOneWidget);

      // Snooze dismisses overlay cleanly
      await tester.ensureVisible(find.text('Snooze 5 min'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Snooze 5 min'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Wake-Up Math Challenge'), findsNothing);

      // 5. Focus & Habits
      await tester.tap(find.text('Focus').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Focus & Habits'), findsOneWidget);

      // 6. Sync & Purple Theme Studio
      await tester.tap(find.text('Sync').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Sync & Purple Theme Studio'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
    });
  });
}
