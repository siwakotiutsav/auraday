import 'package:auraday/main.dart';
import 'package:auraday/models/models.dart';
import 'package:auraday/screens/dashboard_screen.dart';
import 'package:auraday/screens/settings_sync_screen.dart';
import 'package:auraday/services/ai_assistant_service.dart';
import 'package:auraday/services/calendar_sync_service.dart';
import 'package:auraday/services/google_cloud_sync_service.dart';
import 'package:auraday/services/ics_import_service.dart';
import 'package:auraday/services/natural_language_parser.dart';
import 'package:auraday/services/reminder_service.dart';
import 'package:auraday/services/update_service.dart';
import 'package:auraday/services/voice_briefing_service.dart';
import 'package:auraday/services/voice_command_engine.dart';
import 'package:auraday/services/weather_service.dart';
import 'package:auraday/state/aura_provider.dart';
import 'package:auraday/theme/aura_theme.dart';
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
      // Friday Dec 18, 2026 -> next weekday is Monday Dec 21, 2026
      const weekdayRule = RecurrenceConfig(
        frequency: RecurrenceFrequency.weekdays,
        weekdays: [1, 2, 3, 4, 5],
      );
      final next = weekdayRule.nextOccurrence(DateTime(2026, 12, 18, 8, 0));
      expect(next, DateTime(2026, 12, 21, 8, 0));

      // First Monday of Jan 2027 is Jan 4, 2027
      const firstMonRule = RecurrenceConfig(
        frequency: RecurrenceFrequency.monthly,
        nthWeekdayOfMonth: 1,
        weekdayOfMonth: DateTime.monday,
      );
      final nextMon = firstMonRule.nextOccurrence(DateTime(2026, 12, 7, 9, 0));
      expect(nextMon, DateTime(2027, 1, 4, 9, 0));

      // Occurrence cap stops spawning after reaching limit
      const capped = RecurrenceConfig(
        frequency: RecurrenceFrequency.daily,
        endAfterOccurrences: 2,
        completedOccurrences: 1,
      );
      expect(capped.nextOccurrence(DateTime(2026, 12, 14)), isNull);
    });
  });

  group('VoiceBriefingService, Weather & ICS Import', () {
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

  group('Reminders, Quiet Hours & AI Assistant', () {
    test('Quiet Hours defers late task reminders but allows Morning Briefing', () {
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
    });

    test('AI Assistant runs offline planner fallback & tracks usage', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      final resp = await provider.runAiAction(
        AiActionType.breakProjectIntoTasks,
        userInput: 'Senior Capstone',
      );
      expect(resp.text, contains('Senior Capstone'));
      expect(resp.suggestedTasks.length, greaterThanOrEqualTo(2));
      expect(provider.aiSettings.totalRequests, 1);

      final before = provider.todos.length;
      await provider.applyAiSuggestedTasks(resp.suggestedTasks);
      expect(provider.todos.length, before + resp.suggestedTasks.length);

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

    test('Google OAuth detects missing Client ID gracefully with needsSetup', () async {
      final result = await GoogleCloudSyncService.signInWithGoogle(
        clientId: '',
        allowBundledFallback: false,
      );
      expect(result.status, GoogleAuthStatus.needsSetup);
      expect(result.friendlyMessage, isNotEmpty);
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

    test('Theme atmosphere & Focus phase switch cleanly', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await provider.setManualAtmosphere(AuraAtmosphere.twilightOrchid);
      expect(provider.activeAtmosphere, AuraAtmosphere.twilightOrchid);
      provider.setFocusPhase(FocusPhase.shortBreak);
      expect(provider.focusDurationSeconds, 5 * 60);
      provider.dispose();
    });
  });

  group('Natural Voice Profiles, Voice Commands & Privacy Modes', () {
    test('defines Sita (default), Rabina, Utsav, and Ram profiles & native-first defaults', () {
      const defaults = VoiceSystemSettings();
      expect(AuraVoiceProfile.builtInProfiles.length, 4);
      expect(defaults.activeProfile.id, 'sita');
      expect(defaults.preferredEngine, VoiceEnginePreference.systemNative);
      expect(defaults.useUserSystemVoice, isTrue);
      expect(defaults.respectAccessibilitySettings, isTrue);
      expect(AuraVoiceProfile.byId('rabina').name, 'Rabina');
      expect(AuraVoiceProfile.byId('utsav').name, 'Utsav');
      expect(AuraVoiceProfile.byId('ram').name, 'Ram');

      // Platform-specific premium voice ranking tests
      final androidGemini = VoiceBriefingService.classifyNativeVoice(
        name: 'en-us-x-gemini-neural',
        locale: 'en-US',
        platform: TargetPlatform.android,
      );
      final androidBasic = VoiceBriefingService.classifyNativeVoice(
        name: 'basic-tts-voice',
        locale: 'en-US',
        platform: TargetPlatform.android,
      );
      expect(androidGemini.qualityScore, greaterThan(androidBasic.qualityScore));
      expect(androidGemini.isPremium, isTrue);

      final iosSiri = VoiceBriefingService.classifyNativeVoice(
        name: 'com.apple.voice.enhanced.en-US.Siri',
        locale: 'en-US',
        platform: TargetPlatform.iOS,
      );
      expect(iosSiri.tierLabel, contains('Siri'));
      expect(iosSiri.isPremium, isTrue);

      final winNeural = VoiceBriefingService.classifyNativeVoice(
        name: 'Microsoft Aria Online (Natural)',
        locale: 'en-US',
        platform: TargetPlatform.windows,
      );
      final winLegacy = VoiceBriefingService.classifyNativeVoice(
        name: 'Microsoft Zira Desktop',
        locale: 'en-US',
        platform: TargetPlatform.windows,
      );
      expect(winNeural.qualityScore, greaterThan(winLegacy.qualityScore));

      final picked = VoiceBriefingService.pickBestNativeVoice(
        voices: [winLegacy, winNeural],
        profile: AuraVoiceProfile.sita,
      );
      expect(picked?.name, 'Microsoft Aria Online (Natural)');

      final k1 = VoiceBriefingService.computeCacheKey(
        engine: 'kokoro',
        profileId: 'sita',
        speed: 1.0,
        text: 'Good morning',
      );
      final k2 = VoiceBriefingService.computeCacheKey(
        engine: 'kokoro',
        profileId: 'utsav',
        speed: 1.0,
        text: 'Good morning',
      );
      expect(k1, isNot(equals(k2)));
      expect(
        VoiceBriefingService.sanitizeForSpeech('### **Plan** • Item 1'),
        'Plan . Item 1',
      );
    });

    test('parses and executes all core spoken assistant commands', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // 1. Create task tomorrow
      final r1 = await provider.executeVoiceCommand(
        'Create a task to finish my physics report tomorrow.',
        speakConfirmation: false,
      );
      expect(r1.succeeded, isTrue);
      expect(r1.command.intent, VoiceIntentType.createTask);
      expect(
        provider.todos.any((t) => t.title.toLowerCase().contains('physics report')),
        isTrue,
      );

      // 2. Create reminder
      final r2 = await provider.executeVoiceCommand(
        'Remind me to call Rabina at 6 PM.',
        speakConfirmation: false,
      );
      expect(r2.succeeded, isTrue);
      expect(r2.command.intent, VoiceIntentType.createReminder);

      // 3. Complete task
      await provider.addFullTodo(title: 'Grocery shopping');
      final r3 = await provider.executeVoiceCommand(
        'Mark grocery shopping complete.',
        speakConfirmation: false,
      );
      expect(r3.succeeded, isTrue);
      expect(
        provider.todos.firstWhere((t) => t.title == 'Grocery shopping').isCompleted,
        isTrue,
      );

      // 4. Recurring task via voice
      final r4 = await provider.executeVoiceCommand(
        'Add a study session every weekday at 7 PM.',
        speakConfirmation: false,
      );
      expect(r4.succeeded, isTrue);
      expect(r4.command.recurrence.frequency, RecurrenceFrequency.weekdays);

      // 5. Create & move calendar event
      await provider.addCalendarEvent(
        title: 'Dentist Appointment',
        startTime: DateTime(2026, 12, 15, 14, 0),
        endTime: DateTime(2026, 12, 15, 15, 0),
      );
      final r5 = await provider.executeVoiceCommand(
        'Move my dentist appointment to Friday.',
        speakConfirmation: false,
      );
      expect(r5.succeeded, isTrue);
      expect(r5.command.intent, VoiceIntentType.moveCalendarEvent);

      // 6. Create, pause & resume habit via voice
      final r6 = await provider.executeVoiceCommand(
        'Create a habit for walking 30 minutes daily.',
        speakConfirmation: false,
      );
      expect(r6.succeeded, isTrue);
      final rPause = await provider.executeVoiceCommand(
        'Pause habit walking',
        speakConfirmation: false,
      );
      expect(rPause.succeeded, isTrue);
      expect(
        provider.habits
            .firstWhere((h) => h.title.toLowerCase().contains('walking'))
            .isPaused,
        isTrue,
      );
      final rResume = await provider.executeVoiceCommand(
        'Resume habit walking',
        speakConfirmation: false,
      );
      expect(rResume.succeeded, isTrue);
      expect(
        provider.habits
            .firstWhere((h) => h.title.toLowerCase().contains('walking'))
            .isPaused,
        isFalse,
      );

      // 7. Queries & AI Planning
      final rToday = await provider.executeVoiceCommand(
        'What meetings do I have today?',
        speakConfirmation: false,
      );
      expect(rToday.succeeded, isTrue);

      final rOverdue = await provider.executeVoiceCommand(
        'How many tasks are overdue?',
        speakConfirmation: false,
      );
      expect(rOverdue.succeeded, isTrue);

      final rPlan = await provider.executeVoiceCommand(
        'Plan my week.',
        speakConfirmation: false,
      );
      expect(rPlan.succeeded, isTrue);
      expect(rPlan.confirmationSpeech, contains('Weekly Focus Plan'));

      // 8. Local Only Privacy Mode blocks cloud LLM calls cleanly
      await provider.updateVoiceSettings(
        provider.voiceSettings.copyWith(
          privacyMode: ExecutionPrivacyMode.localOnly,
        ),
      );
      final aiLocal = await provider.runAiAction(
        AiActionType.suggestPriorities,
        speakResponse: false,
      );
      expect(aiLocal.providerUsed, contains('Local Only'));

      provider.dispose();
    });
  });

  group('AI Productivity Orchestrator, Focus Mode & Wake Word Support', () {
    test('orchestrator classifies productivity commands, rejects general chat & executes actions', () async {
      expect(
        AiAssistantService.classifyProductivityRequest('Plan my week.'),
        AiActionType.planMyWeek,
      );
      expect(
        AiAssistantService.classifyProductivityRequest("What's most important today?"),
        AiActionType.whatsMostImportantToday,
      );
      expect(
        AiAssistantService.classifyProductivityRequest('Move low priority tasks.'),
        AiActionType.moveLowPriorityTasks,
      );
      expect(
        AiAssistantService.classifyProductivityRequest('Create a study schedule.'),
        AiActionType.generateStudySchedule,
      );
      expect(
        AiAssistantService.classifyProductivityRequest('Generate focus blocks.'),
        AiActionType.generateFocusBlocks,
      );
      expect(
        AiAssistantService.classifyProductivityRequest('Prepare for my deadline.'),
        AiActionType.prepareForDeadline,
      );
      expect(
        AiAssistantService.classifyProductivityRequest('Tell me a random joke about penguins'),
        isNull,
      );

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // Add 1 urgent deadline task and 1 low-priority My Day task
      await provider.addFullTodo(
        title: 'Submit Final Thesis',
        priority: TaskPriority.urgent,
        dueDate: DateTime.now().add(const Duration(days: 2)),
        inMyDay: true,
      );
      await provider.addFullTodo(
        title: 'Sort old desk cables',
        priority: TaskPriority.low,
        dueDate: DateTime.now(),
        inMyDay: true,
      );

      // Move low-priority tasks
      final moveResp = await provider.runOrchestratorPrompt(
        'Move low priority tasks.',
        speakResponse: false,
      );
      expect(moveResp.taskReschedules.length, 1);
      final moved = await provider.applyAiTaskReschedules(moveResp.taskReschedules);
      expect(moved, 1);
      expect(
        provider.todos.firstWhere((t) => t.title == 'Sort old desk cables').inMyDay,
        isFalse,
      );

      // Generate & schedule focus blocks
      final blockResp = await provider.runOrchestratorPrompt(
        'Generate focus blocks.',
        speakResponse: false,
      );
      expect(blockResp.suggestedTimeBlocks, isNotEmpty);
      final addedBlocks = await provider.applyAiTimeBlocks(blockResp.suggestedTimeBlocks);
      expect(addedBlocks, greaterThanOrEqualTo(1));
      expect(provider.events.length, addedBlocks);

      // Off-topic general chat redirects back to productivity actions
      final redirect = await provider.runOrchestratorPrompt(
        'Tell me a random joke about penguins',
        speakResponse: false,
      );
      expect(redirect.text, contains('Productivity Actions'));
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

      // Track task completion inside Focus Mode
      await provider.completeFocusedTaskInSession();
      expect(provider.focusTasksCompletedToday, 1);
      expect(provider.todos.firstWhere((t) => t.id == task.id).isCompleted, isTrue);

      // Finish focus block -> logs session, releases suppression, triggers break reminder
      await provider.completeCurrentFocusBlock(speakAlert: false);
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

    test('Wake Word supports Hey Aura, Aura, custom phrases & full voice workflow', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // Default wake phrases include Hey Aura & Aura
      expect(provider.voiceSettings.wakePhrases, containsAll(['Hey Aura', 'Aura']));

      // Full workflow: "Hey Aura, remind me to submit my paper Friday."
      final out1 = await provider.processWakeWordUtterance(
        'Hey Aura, remind me to submit my paper Friday.',
        requireWakeWord: true,
        speakConfirmation: false,
      );
      expect(out1, isNotNull);
      expect(out1!.succeeded, isTrue);
      expect(out1.triggeredWakePhrase, 'Hey Aura');
      expect(out1.confirmationSpeech, startsWith('Done. Reminder created for'));
      expect(provider.wakeWorkflowStage, WakeWordWorkflowStage.confirmed);
      expect(
        provider.reminders.any((r) => r.title.toLowerCase().contains('submit my paper')),
        isTrue,
      );

      // Standby ignores non-wake utterances when requireWakeWord is true
      final ignored = await provider.processWakeWordUtterance(
        'random background conversation',
        requireWakeWord: true,
        speakConfirmation: false,
      );
      expect(ignored, isNull);
      expect(provider.wakeWorkflowStage, WakeWordWorkflowStage.standby);

      // Wake word alone transitions to listening
      final wakeOnly = await provider.processWakeWordUtterance(
        'Hey Aura',
        requireWakeWord: true,
        speakConfirmation: false,
      );
      expect(wakeOnly!.triggeredWakePhrase, 'Hey Aura');
      expect(provider.wakeWorkflowStage, WakeWordWorkflowStage.listening);

      // Custom wake phrase support
      await provider.addCustomWakePhrase('Okay Sita');
      expect(provider.voiceSettings.wakePhrases, contains('Okay Sita'));
      final customOut = await provider.processWakeWordUtterance(
        'Okay Sita, generate focus blocks.',
        requireWakeWord: true,
        speakConfirmation: false,
      );
      expect(customOut!.succeeded, isTrue);
      expect(customOut.triggeredWakePhrase, 'Okay Sita');
      expect(provider.events, isNotEmpty);
      provider.dispose();
    });
  });

  group('Application Update System', () {
    test('compares semantic versions, enforces frequencies, Skip Version & Remind Later', () async {
      expect(UpdateService.isNewerVersion('2.6.0', '2.5.0'), isTrue);
      expect(UpdateService.isNewerVersion('v2.5.1', '2.5.0'), isTrue);
      expect(UpdateService.isNewerVersion('2.5.0', '2.5.0-beta.1'), isTrue);
      expect(UpdateService.isNewerVersion('2.4.9', '2.5.0'), isFalse);

      final now = DateTime(2026, 12, 15, 12, 0);
      expect(
        UpdateService.shouldAutoCheck(
          const UpdatePreferences(frequency: UpdateCheckFrequency.everyLaunch),
          now: now,
        ),
        isTrue,
      );
      expect(
        UpdateService.shouldAutoCheck(
          UpdatePreferences(
            frequency: UpdateCheckFrequency.daily,
            lastCheckedAt: now.subtract(const Duration(hours: 6)),
          ),
          now: now,
        ),
        isFalse,
      );
      expect(
        UpdateService.shouldAutoCheck(
          UpdatePreferences(
            frequency: UpdateCheckFrequency.weekly,
            lastCheckedAt: now.subtract(const Duration(days: 8)),
          ),
          now: now,
        ),
        isTrue,
      );
      expect(
        UpdateService.shouldAutoCheck(
          const UpdatePreferences(frequency: UpdateCheckFrequency.manualOnly),
          now: now,
        ),
        isFalse,
      );

      // Platform asset selection
      final mockAssets = [
        {
          'name': 'Koshira-Setup-Windows-arm64.exe',
          'browser_download_url': 'https://example.com/win-arm64.exe',
        },
        {
          'name': 'Koshira-Setup-Windows-x64.exe',
          'browser_download_url': 'https://example.com/win-x64.exe',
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

      // Provider Skip Version & Remind Me Later behavior
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      provider.setDetectedUpdateForTest(
        const AppUpdateInfo(
          latestVersion: '2.9.0',
          releaseUrl: 'https://github.com/siwakotiutsav/koshira/releases/tag/v2.9.0',
          releaseNotes: 'Test release notes',
          hasUpdate: true,
        ),
      );
      expect(provider.shouldShowUpdatePrompt, isTrue);

      await provider.remindUpdateLater();
      expect(provider.shouldShowUpdatePrompt, isFalse);

      await provider.skipUpdateVersion('2.9.0');
      expect(provider.updatePrefs.skippedVersion, '2.9.0');
      expect(provider.shouldShowUpdatePrompt, isFalse);

      await provider.setUpdateFrequency(UpdateCheckFrequency.monthly);
      expect(provider.updatePrefs.frequency, UpdateCheckFrequency.monthly);
      expect(UpdateCheckFrequency.everyLaunch.label, 'Check on startup');
      expect(UpdateSourceType.values, [UpdateSourceType.githubReleases]);

      // Local-first JSON backup export/import round-trip (zero developer servers)
      await provider.addFullTodo(title: 'Local Privacy Backup Task');
      final exported = provider.exportLocalBackupJson();
      provider.dispose();

      SharedPreferences.setMockInitialValues({});
      final restored = AuraProvider();
      await restored.initialize(fetchLiveWeather: false, skipWelcome: true);
      expect(restored.todos, isEmpty);
      final ok = await restored.importLocalBackupJson(exported);
      expect(ok, isTrue);
      expect(
        restored.todos.any((t) => t.title == 'Local Privacy Backup Task'),
        isTrue,
      );
      restored.dispose();
    });
  });

  group('Clean Workspace & Interactive Product Tour', () {
    test('new users start with a completely clean workspace (no sample data)', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false);

      expect(provider.todos, isEmpty);
      expect(provider.habits, isEmpty);
      expect(provider.lists, isEmpty);
      expect(provider.reminders, isEmpty);
      expect(provider.events, isEmpty);
      expect(provider.alarms, isEmpty);
      expect(provider.completedFocusSessionsToday, 0);
      expect(provider.todayCompletionRatio, 0.0);
      expect(provider.oauth.demoMode, isFalse);
      expect(provider.hasCompletedProductTour, isFalse);
      provider.dispose();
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

      // Slide 1..7 of Interactive Product Tour
      const tourTitles = [
        'Koshira Overview',
        'Calendar Integration',
        'Task Management',
        'Habits and Reminders',
        'AI Assistant',
        'Voice Assistant',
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

      // Proceed from Product Tour to 8-Step Setup Wizard
      await tester.tap(find.text('Continue to Setup'));
      await tester.pumpAndSettle();

      expect(find.text('Step 1 of 8'), findsOneWidget);
      expect(find.text('Welcome to Koshira'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 8'), findsOneWidget);
      expect(find.text('Select Preferred Services'), findsOneWidget);

      await tester.tap(find.text('Skip Setup'));
      await tester.pumpAndSettle();
      expect(find.text('Play Morning Briefing'), findsOneWidget);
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

    testWidgets('navigates all 7 tabs, Smart To-Do Wizard, Calendar Wizard, AI & Reminders', (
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

      // 1. My Day + open Reminders Notification Center
      expect(find.text('Play Morning Briefing'), findsOneWidget);
      await tester.tap(find.byTooltip('Reminders & Notification Center'));
      await tester.pumpAndSettle();
      expect(find.text('Reminders & Notification Center'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. To-Do + Smart To-Do Wizard
      await tester.tap(find.text('To-Do').last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('To-Do Wizard'));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 · What do you want to accomplish?'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create Wizard Plan'));
      await tester.pumpAndSettle();
      expect(find.text('Finish research paper'), findsWidgets);

      // 3. Calendar + Calendar Setup Wizard
      await tester.tap(find.text('Calendar').last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Wizard').last);
      await tester.pumpAndSettle();
      expect(find.text('Calendar Setup Wizard'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 4. Briefing + Wake-Up Alarm Overlay
      await tester.tap(find.text('Briefing').last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Simulate Wake-Up Alarm'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Wake-Up Math Challenge'), findsOneWidget);
      await tester.ensureVisible(find.text('Snooze 5 min'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Snooze 5 min'));
      await tester.pump(const Duration(milliseconds: 300));

      // 5. AI Assistant + AI Voice Controls + AI Settings
      await tester.tap(find.text('AI').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Koshira AI Assistant'), findsOneWidget);
      expect(find.text('Voice: Sita'), findsOneWidget);

      // Open Voice & Privacy Studio and verify native-first voice UI & profiles
      await tester.tap(find.text('Voice: Sita'));
      await tester.pumpAndSettle();
      expect(find.text('Koshira Voice & Privacy Studio'), findsOneWidget);
      expect(find.text('Native Operating System Voice'), findsOneWidget);
      final voiceScrollable = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Sita'),
        200,
        scrollable: voiceScrollable,
      );
      expect(find.text('Sita'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Rabina'),
        200,
        scrollable: voiceScrollable,
      );
      expect(find.text('Rabina'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Utsav'),
        200,
        scrollable: voiceScrollable,
      );
      expect(find.text('Utsav'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ram'),
        200,
        scrollable: voiceScrollable,
      );
      expect(find.text('Ram'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('AI Settings'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('AI Provider & Model Settings'), findsOneWidget);

      // Open Global Voice Assistant Sheet via floating mic button
      await tester.tap(find.byTooltip('Voice Assistant (Sita)'));
      await tester.pumpAndSettle();
      expect(find.text('Koshira Voice Assistant'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 6. Focus & Habits
      await tester.tap(find.text('Focus').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Focus & Habits'), findsOneWidget);

      // 7. Sync & Theme Studio + Restart Interactive Product Tour from Settings
      await tester.tap(find.text('Sync').last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Sync & Purple Theme Studio'), findsOneWidget);
      // Verify manual Google OAuth Client ID entry is removed & zero AuraDay branding appears
      expect(find.textContaining('Google OAuth Client ID'), findsNothing);
      expect(find.textContaining('Custom Google OAuth Override'), findsNothing);
      expect(find.textContaining('AuraDay'), findsNothing);
      final settingsScrollable = find
          .descendant(
            of: find.byType(SettingsSyncScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Re-run 8-Step Setup Wizard'),
        250,
        scrollable: settingsScrollable,
      );
      await tester.ensureVisible(find.text('Restart Interactive Product Tour'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restart Interactive Product Tour'));
      await tester.pumpAndSettle();
      expect(find.text('Koshira Tour'), findsOneWidget);
      expect(find.text('Koshira Overview'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Restart Interactive Product Tour'), findsOneWidget);

      // Open About Koshira dialog and verify branding & tagline
      await tester.ensureVisible(find.text('About Koshira'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('About Koshira'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Todo & AI Companion'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Open Settings -> Updates and verify required labels & buttons
      await tester.ensureVisible(find.text('Updates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Updates'));
      await tester.pumpAndSettle();
      expect(find.text('Application Updates'), findsOneWidget);
      expect(find.text('Current Version'), findsOneWidget);
      expect(find.text('Latest Version'), findsOneWidget);
      expect(find.text('Last Checked'), findsOneWidget);
      expect(find.text('Update Channel'), findsWidgets);
      expect(find.text('Check Now'), findsOneWidget);
      expect(find.text('Update Now'), findsOneWidget);
      expect(find.text('Remind Me Later'), findsOneWidget);
      expect(find.text('Skip Version'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    });
  });
}
