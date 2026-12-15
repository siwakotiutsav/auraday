import 'dart:async';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/ai_assistant_service.dart';
import '../services/calendar_sync_service.dart';
import '../services/google_cloud_sync_service.dart';
import '../services/ics_import_service.dart';
import '../services/natural_language_parser.dart';
import '../services/platform_audio_player.dart';
import '../services/reminder_service.dart';
import '../services/storage_service.dart';
import '../services/update_service.dart';
import '../services/voice_briefing_service.dart';
import '../services/voice_command_engine.dart';
import '../services/weather_service.dart';
import '../theme/aura_theme.dart';

enum FocusPhase { focus, shortBreak, longBreak }

class AuraProvider extends ChangeNotifier {
  final StorageService _storage = StorageService();
  final VoiceBriefingService voiceService = VoiceBriefingService();
  final Uuid _uuid = const Uuid();

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  // Theme & Atmosphere
  ThemeMode _themeMode = ThemeMode.dark;
  bool _dynamicAtmosphere = true;
  AuraAtmosphere _manualAtmosphere = AuraAtmosphere.dawnLavender;
  bool _useFahrenheit = true;

  ThemeMode get themeMode => _themeMode;
  bool get dynamicAtmosphere => _dynamicAtmosphere;
  AuraAtmosphere get manualAtmosphere => _manualAtmosphere;
  bool get useFahrenheit => _useFahrenheit;

  AuraAtmosphere get activeAtmosphere => _dynamicAtmosphere
      ? AuraAtmosphereX.fromHour(DateTime.now().hour)
      : _manualAtmosphere;

  // Data collections
  List<TodoListModel> _lists = [];
  List<TodoItem> _todos = [];
  List<CalendarEvent> _events = [];
  List<AlarmModel> _alarms = [];
  List<HabitItem> _habits = [];
  MorningBriefingConfig _briefingConfig = const MorningBriefingConfig();
  WeatherData _weather = WeatherService.fallbackWeather();
  OAuthIntegrationState _oauth = const OAuthIntegrationState();

  bool _isSyncingCalendar = false;
  String _syncStatusMessage = 'Demo Mode · Outlook & Google active';
  bool _isLoadingWeather = false;

  // User Profile & Multi-Device Google Drive Cloud Sync
  UserProfile _userProfile = const UserProfile();
  bool _hasCompletedWelcome = false;
  bool _autoCloudSync = true;
  bool _isCloudSyncing = false;
  String _cloudSyncStatus = 'Local device only · Sign in with Gmail to sync';
  GoogleAccessVerification? _googleVerification;
  Timer? _cloudSyncDebounce;

  // vNext: 8-Step Onboarding, Reminders, Quiet Hours, AI, Calendar Colors, Auto-Update
  OnboardingProgress _onboardingProgress = const OnboardingProgress();
  List<ReminderItem> _reminders = [];
  QuietHoursConfig _quietHours = const QuietHoursConfig();
  AiSettings _aiSettings = const AiSettings();
  CalendarColorPrefs _calendarColors = const CalendarColorPrefs();
  AppUpdateInfo? _availableUpdate;
  bool _isAiBusy = false;
  AiAssistantResponse? _lastAiResponse;
  final Set<String> _dispatchedReminderIds = {};

  // v2.1: Unified Natural Voice System, Voice Profiles & Voice Commands
  VoiceSystemSettings _voiceSettings = const VoiceSystemSettings();
  VoiceCommandOutcome? _lastVoiceCommandOutcome;
  bool _isListeningForVoice = false;

  // Live Alarm ringing state
  AlarmModel? _ringingAlarm;
  String? _lastTriggeredAlarmMinuteKey;
  Timer? _clockTimer;

  // Built-in Pomodoro Focus Timer
  Timer? _focusTimer;
  FocusPhase _focusPhase = FocusPhase.focus;
  int _focusDurationSeconds = 25 * 60;
  int _focusRemainingSeconds = 25 * 60;
  bool _isFocusRunning = false;
  String? _focusedTaskId;
  int _completedFocusSessionsToday = 2;

  List<TodoListModel> get lists => List.unmodifiable(_lists);
  List<TodoItem> get todos => List.unmodifiable(_todos);
  List<CalendarEvent> get events => List.unmodifiable(_events);
  List<AlarmModel> get alarms => List.unmodifiable(_alarms);
  List<HabitItem> get habits => List.unmodifiable(_habits);
  MorningBriefingConfig get briefingConfig => _briefingConfig;
  WeatherData get weather => _weather;
  OAuthIntegrationState get oauth => _oauth;

  bool get isSyncingCalendar => _isSyncingCalendar;
  String get syncStatusMessage => _syncStatusMessage;
  bool get isLoadingWeather => _isLoadingWeather;
  bool get isSpeakingBriefing => voiceService.isSpeaking;
  AlarmModel? get ringingAlarm => _ringingAlarm;

  UserProfile get userProfile => _userProfile;
  bool get hasCompletedWelcome => _hasCompletedWelcome;
  bool get autoCloudSync => _autoCloudSync;
  bool get isCloudSyncing => _isCloudSyncing;
  String get cloudSyncStatus => _cloudSyncStatus;
  GoogleAccessVerification? get googleVerification => _googleVerification;

  OnboardingProgress get onboardingProgress => _onboardingProgress;
  List<ReminderItem> get reminders => List.unmodifiable(_reminders);
  List<ReminderItem> get activeReminders =>
      _reminders.where((r) => !r.isCompleted && !r.isDismissed).toList();
  List<ReminderItem> get dueReminders =>
      _reminders.where((r) => r.isDueNow).toList();
  QuietHoursConfig get quietHours => _quietHours;
  AiSettings get aiSettings => _aiSettings;
  CalendarColorPrefs get calendarColors => _calendarColors;
  AppUpdateInfo? get availableUpdate => _availableUpdate;
  bool get isAiBusy => _isAiBusy;
  AiAssistantResponse? get lastAiResponse => _lastAiResponse;

  VoiceSystemSettings get voiceSettings => _voiceSettings;
  AuraVoiceProfile get activeVoiceProfile => _voiceSettings.activeProfile;
  VoiceCommandOutcome? get lastVoiceCommandOutcome => _lastVoiceCommandOutcome;
  bool get isListeningForVoice => _isListeningForVoice;
  String get lastVoiceEngineUsed => voiceService.lastEngineUsed;

  FocusPhase get focusPhase => _focusPhase;
  int get focusDurationSeconds => _focusDurationSeconds;
  int get focusRemainingSeconds => _focusRemainingSeconds;
  bool get isFocusRunning => _isFocusRunning;
  String? get focusedTaskId => _focusedTaskId;
  int get completedFocusSessionsToday => _completedFocusSessionsToday;

  TodoItem? get focusedTask {
    if (_focusedTaskId == null) return null;
    for (final t in _todos) {
      if (t.id == _focusedTaskId) return t;
    }
    return null;
  }

  static const List<WizardTemplate> wizardTemplates = [
    WizardTemplate(
      id: 'wiz_project',
      name: 'Project Kickoff',
      subtitle: 'Break a big goal into milestone steps',
      iconName: 'rocket',
      defaultListId: 'work',
      defaultPriority: TaskPriority.high,
      suggestedSteps: [
        'Define clear outcome & success criteria',
        'Gather reference docs and stakeholders',
        'Draft first milestone & timeline',
        'Schedule review block on calendar',
        'Complete final polish & ship',
      ],
    ),
    WizardTemplate(
      id: 'wiz_morning',
      name: 'Morning Power Routine',
      subtitle: 'Structured daily start synced with your alarm',
      iconName: 'sunny',
      defaultListId: 'health',
      defaultPriority: TaskPriority.medium,
      defaultRecurrence: RecurrenceRule.daily,
      suggestedSteps: [
        'Drink a full glass of water',
        '10-minute stretch or walk',
        'Listen to AuraDay morning briefing',
        'Pick top 3 priorities for My Day',
      ],
    ),
    WizardTemplate(
      id: 'wiz_study',
      name: 'Deep Study Sprint',
      subtitle: 'Focused exam or skill-building checklist',
      iconName: 'school',
      defaultListId: 'personal',
      defaultPriority: TaskPriority.high,
      suggestedSteps: [
        'Outline key chapters or topics',
        'Run two 25-minute Pomodoro study blocks',
        'Summarize notes in own words',
        'Test recall with practice questions',
      ],
    ),
    WizardTemplate(
      id: 'wiz_trip',
      name: 'Travel & Packing Wizard',
      subtitle: 'Never forget essentials before departure',
      iconName: 'flight',
      defaultListId: 'personal',
      defaultPriority: TaskPriority.medium,
      suggestedSteps: [
        'Check destination weather forecast',
        'Pack clothes, chargers & toiletries',
        'Confirm flights, hotel & calendar invites',
        'Download offline maps & boarding passes',
      ],
    ),
    WizardTemplate(
      id: 'wiz_custom',
      name: 'Blank Custom Wizard',
      subtitle: 'Build your own multi-step plan from scratch',
      iconName: 'sparkles',
      defaultListId: 'personal',
      defaultPriority: TaskPriority.medium,
      suggestedSteps: [
        'Step 1: Prepare materials',
        'Step 2: Core execution',
        'Step 3: Review and wrap up',
      ],
    ),
  ];

  AuraProvider() {
    voiceService.onSpeakingStateChanged = notifyListeners;
  }

  Future<void> initialize({
    bool fetchLiveWeather = true,
    bool skipWelcome = false,
  }) async {
    if (_isLoaded) return;

    await _loadOrSeedData();
    if (skipWelcome) {
      _hasCompletedWelcome = true;
    }
    _isLoaded = true;
    notifyListeners();

    _startAlarmClockTicker();

    if (fetchLiveWeather) {
      unawaited(refreshWeather());
      unawaited(checkForAppUpdates());
    }

    if (_userProfile.isSignedIn && _autoCloudSync) {
      unawaited(syncCloudNow(silent: true));
    }
  }

  Future<void> _loadOrSeedData() async {
    final prefs = await _storage.loadPrefs();
    if (prefs != null) {
      final modeName = prefs['themeMode'] as String? ?? 'dark';
      _themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => ThemeMode.dark,
      );
      _dynamicAtmosphere = prefs['dynamicAtmosphere'] as bool? ?? true;
      final atmoName = prefs['manualAtmosphere'] as String? ?? 'dawnLavender';
      _manualAtmosphere = AuraAtmosphere.values.firstWhere(
        (a) => a.name == atmoName,
        orElse: () => AuraAtmosphere.dawnLavender,
      );
      _useFahrenheit = prefs['useFahrenheit'] as bool? ?? true;
      _completedFocusSessionsToday = prefs['focusSessions'] as int? ?? 2;
    }

    final savedLists = await _storage.loadLists();
    if (savedLists != null && savedLists.isNotEmpty) {
      _lists = savedLists
          .map((e) => TodoListModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _lists = const [
        TodoListModel(
          id: 'personal',
          name: 'Personal',
          iconName: 'home',
          colorValue: 0xFF8B5CF6,
          isBuiltIn: true,
        ),
        TodoListModel(
          id: 'work',
          name: 'Work & Projects',
          iconName: 'work',
          colorValue: 0xFFA855F7,
          isBuiltIn: true,
        ),
        TodoListModel(
          id: 'health',
          name: 'Health & Wellness',
          iconName: 'fitness',
          colorValue: 0xFFEC4899,
          isBuiltIn: true,
        ),
        TodoListModel(
          id: 'groceries',
          name: 'Errands & Shopping',
          iconName: 'shopping',
          colorValue: 0xFF6366F1,
          isBuiltIn: true,
        ),
      ];
    }

    final savedOAuth = await _storage.loadOAuth();
    if (savedOAuth != null) {
      _oauth = OAuthIntegrationState.fromJson(savedOAuth);
    } else if (AppConfig.hasBundledGoogleAuth || AppConfig.hasBundledOutlookAuth) {
      _oauth = OAuthIntegrationState(
        demoMode: true,
        googleClientId: AppConfig.googleClientId,
        outlookClientId: AppConfig.outlookClientId,
      );
    }

    final savedProfile = await _storage.loadUserProfile();
    if (savedProfile != null) {
      _userProfile = UserProfile.fromJson(savedProfile);
      if (_userProfile.isSignedIn) {
        _cloudSyncStatus = 'Signed in as ${_userProfile.email}';
      }
    }
    final savedOnboarding = await _storage.loadOnboardingProgress();
    if (savedOnboarding != null) {
      _onboardingProgress = OnboardingProgress.fromJson(savedOnboarding);
    }
    _hasCompletedWelcome =
        _onboardingProgress.completed ||
        await _storage.isOnboardingDone() ||
        _userProfile.isSignedIn;
    if (prefs != null) {
      _autoCloudSync = prefs['autoCloudSync'] as bool? ?? true;
    }

    final savedQuiet = await _storage.loadQuietHours();
    if (savedQuiet != null) {
      _quietHours = QuietHoursConfig.fromJson(savedQuiet);
    }

    final savedAi = await _storage.loadAiSettings();
    if (savedAi != null) {
      _aiSettings = AiSettings.fromJson(savedAi);
    }

    final savedCalColors = await _storage.loadCalendarColors();
    if (savedCalColors != null) {
      _calendarColors = CalendarColorPrefs.fromJson(savedCalColors);
    }

    final savedVoice = await _storage.loadVoiceSettings();
    if (savedVoice != null) {
      _voiceSettings = VoiceSystemSettings.fromJson(savedVoice);
    }

    final savedReminders = await _storage.loadReminders();
    if (savedReminders != null && savedReminders.isNotEmpty) {
      _reminders = savedReminders
          .map((e) => ReminderItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    _refreshSmartReminders();

    final savedWeather = await _storage.loadWeather();
    if (savedWeather != null) {
      _weather = WeatherData.fromJson(savedWeather);
    }

    final savedBriefing = await _storage.loadBriefing();
    if (savedBriefing != null) {
      _briefingConfig = MorningBriefingConfig.fromJson(savedBriefing);
    }

    final savedTodos = await _storage.loadTodos();
    if (savedTodos != null && savedTodos.isNotEmpty) {
      _todos = savedTodos
          .map((e) => TodoItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _seedInitialTodos();
    }

    final savedEvents = await _storage.loadEvents();
    if (savedEvents != null && savedEvents.isNotEmpty) {
      _events = savedEvents
          .map((e) => CalendarEvent.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      final demo = CalendarSyncService.buildDemoSyncData();
      _events = demo.events;
      for (final st in demo.scheduledTodos) {
        if (!_todos.any((t) => t.id == st.id)) {
          _todos.add(st);
        }
      }
      _syncStatusMessage = demo.message;
    }

    final savedAlarms = await _storage.loadAlarms();
    if (savedAlarms != null && savedAlarms.isNotEmpty) {
      _alarms = savedAlarms
          .map((e) => AlarmModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _alarms = const [
        AlarmModel(
          id: 'alarm_morning_1',
          label: 'Morning Voice Briefing',
          hour: 7,
          minute: 0,
          enabled: true,
          weekdays: [1, 2, 3, 4, 5],
          speakMorningBriefing: true,
          gradualFadeIn: true,
          challengeType: WakeChallengeType.mathPuzzle,
        ),
        AlarmModel(
          id: 'alarm_weekend_1',
          label: 'Weekend Slow Sunrise',
          hour: 8,
          minute: 30,
          enabled: false,
          weekdays: [6, 7],
          speakMorningBriefing: true,
          gradualFadeIn: true,
          challengeType: WakeChallengeType.tapSequence,
        ),
      ];
    }

    final savedHabits = await _storage.loadHabits();
    if (savedHabits != null && savedHabits.isNotEmpty) {
      _habits = savedHabits
          .map((e) => HabitItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      final now = DateTime.now();
      String iso(int daysAgo) {
        final d = now.subtract(Duration(days: daysAgo));
        return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      }

      _habits = [
        HabitItem(
          id: 'hab_1',
          title: 'Morning Hydration',
          iconName: 'water',
          completedDates: [iso(4), iso(3), iso(2), iso(1), iso(0)],
        ),
        HabitItem(
          id: 'hab_2',
          title: '20m Deep Focus',
          iconName: 'bolt',
          completedDates: [iso(3), iso(2), iso(1)],
        ),
        HabitItem(
          id: 'hab_3',
          title: 'Evening Plan Review',
          iconName: 'moon',
          completedDates: [iso(5), iso(4), iso(2), iso(1)],
        ),
        HabitItem(
          id: 'hab_4',
          title: '30m Movement',
          iconName: 'fitness',
          completedDates: [iso(2), iso(1), iso(0)],
        ),
      ];
    }
  }

  void _seedInitialTodos() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _todos = [
      TodoItem(
        id: 'todo_1',
        title: 'Launch AuraDay v1.0 on GitHub',
        notes: 'Verify Android, iOS, Windows, macOS & Ubuntu builds',
        listId: 'work',
        isImportant: true,
        inMyDay: true,
        dueDate: today.add(const Duration(hours: 17)),
        priority: TaskPriority.urgent,
        estimatedMinutes: 45,
        subTasks: const [
          SubTask(id: 'st_1', title: 'Polish purple UI & dynamic theme', isCompleted: true),
          SubTask(id: 'st_2', title: 'Test voice morning briefing script', isCompleted: true),
          SubTask(id: 'st_3', title: 'Review Outlook & Google calendar sync', isCompleted: false),
          SubTask(id: 'st_4', title: 'Push release tag v1.0.0 to GitHub', isCompleted: false),
        ],
        createdAt: today,
      ),
      TodoItem(
        id: 'todo_2',
        title: '30-minute morning workout & stretch',
        listId: 'health',
        inMyDay: true,
        dueDate: today.add(const Duration(hours: 8)),
        priority: TaskPriority.medium,
        recurrence: RecurrenceRule.daily,
        estimatedMinutes: 30,
        subTasks: const [
          SubTask(id: 'st_2a', title: 'Warm-up mobility (5 min)', isCompleted: true),
          SubTask(id: 'st_2b', title: 'Core & cardio circuit', isCompleted: false),
        ],
        createdAt: today,
      ),
      TodoItem(
        id: 'todo_3',
        title: 'Pick up fresh berries, oat milk & coffee beans',
        listId: 'groceries',
        inMyDay: true,
        dueDate: today.add(const Duration(hours: 18)),
        priority: TaskPriority.low,
        estimatedMinutes: 20,
        createdAt: today,
      ),
      TodoItem(
        id: 'todo_4',
        title: 'Prepare weekend trip packing list',
        listId: 'personal',
        inMyDay: false,
        dueDate: today.add(const Duration(days: 2, hours: 10)),
        priority: TaskPriority.medium,
        estimatedMinutes: 15,
        subTasks: const [
          SubTask(id: 'st_4a', title: 'Check 3-day weather forecast', isCompleted: false),
          SubTask(id: 'st_4b', title: 'Pack portable charger & headphones', isCompleted: false),
        ],
        createdAt: today,
      ),
    ];
  }

  // --- Derived Views & Metrics ---

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<TodoItem> get myDayTodos {
    final now = DateTime.now();
    return _todos
        .where((t) =>
            t.inMyDay || (t.dueDate != null && _isSameDay(t.dueDate!, now)))
        .toList()
      ..sort(_compareTodos);
  }

  List<TodoItem> get importantTodos =>
      _todos.where((t) => t.isImportant && !t.isCompleted).toList()
        ..sort(_compareTodos);

  List<TodoItem> get plannedTodos =>
      _todos.where((t) => t.dueDate != null).toList()
        ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));

  List<TodoItem> get calendarSyncedTodos => _todos
      .where((t) =>
          t.source == TaskSource.outlook ||
          t.source == TaskSource.google ||
          t.listId == 'from_calendars')
      .toList()
    ..sort(_compareTodos);

  List<TodoItem> todosForList(String listId) =>
      _todos.where((t) => t.listId == listId).toList()..sort(_compareTodos);

  List<CalendarEvent> eventsForDay(DateTime day) =>
      _events.where((e) => _isSameDay(e.startTime, day)).toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

  List<CalendarEvent> get todayEvents => eventsForDay(DateTime.now());

  double get todayCompletionRatio {
    final todayItems = myDayTodos;
    if (todayItems.isEmpty) return 1.0;
    final done = todayItems.where((t) => t.isCompleted).length;
    return done / todayItems.length;
  }

  int get topHabitStreak {
    final now = DateTime.now();
    int best = 0;
    for (final h in _habits) {
      final s = h.currentStreak(now);
      if (s > best) best = s;
    }
    return best;
  }

  int _compareTodos(TodoItem a, TodoItem b) {
    if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
    if (a.isImportant != b.isImportant) return a.isImportant ? -1 : 1;
    return b.priority.index.compareTo(a.priority.index);
  }

  // --- Task & Subtask Mutations ---

  Future<TodoItem> addQuickTask(String rawInput, {String? fallbackListId}) async {
    final parsed = NaturalLanguageParser.parse(rawInput);
    String resolvedListId = fallbackListId ?? 'personal';
    if (parsed.listTag != null) {
      final match = _lists.where(
        (l) => l.name.toLowerCase().contains(parsed.listTag!.toLowerCase()),
      );
      if (match.isNotEmpty) {
        resolvedListId = match.first.id;
      } else {
        final newList = await createList(parsed.listTag!, 'label', 0xFF9333EA);
        resolvedListId = newList.id;
      }
    }

    final item = TodoItem(
      id: _uuid.v4(),
      title: parsed.title,
      listId: resolvedListId,
      inMyDay: parsed.inMyDay,
      dueDate: parsed.dueDate,
      priority: parsed.priority,
      isImportant: parsed.priority == TaskPriority.urgent,
      recurrence: parsed.recurrence,
      recurrenceConfig: parsed.recurrenceConfig,
      createdAt: DateTime.now(),
    );
    _todos.insert(0, item);
    _refreshSmartReminders();
    notifyListeners();
    await _persistTodos();
    return item;
  }

  Future<TodoItem> addFullTodo({
    required String title,
    String notes = '',
    String listId = 'personal',
    bool inMyDay = true,
    bool isImportant = false,
    DateTime? dueDate,
    DateTime? reminderAt,
    TaskPriority priority = TaskPriority.medium,
    RecurrenceRule recurrence = RecurrenceRule.none,
    RecurrenceConfig? recurrenceConfig,
    List<String> stepTitles = const [],
    int estimatedMinutes = 25,
    bool alsoCreateCalendarBlock = false,
  }) async {
    final resolvedConfig = recurrenceConfig ??
        switch (recurrence) {
          RecurrenceRule.none => const RecurrenceConfig(),
          RecurrenceRule.daily =>
            const RecurrenceConfig(frequency: RecurrenceFrequency.daily),
          RecurrenceRule.weekdays => const RecurrenceConfig(
              frequency: RecurrenceFrequency.weekdays,
              weekdays: [1, 2, 3, 4, 5],
            ),
          RecurrenceRule.weekly =>
            const RecurrenceConfig(frequency: RecurrenceFrequency.weekly),
          RecurrenceRule.monthly =>
            const RecurrenceConfig(frequency: RecurrenceFrequency.monthly),
        };
    final item = TodoItem(
      id: _uuid.v4(),
      title: title.trim(),
      notes: notes.trim(),
      listId: listId,
      inMyDay: inMyDay,
      isImportant: isImportant,
      dueDate: dueDate,
      reminderAt: reminderAt,
      priority: priority,
      recurrence: recurrence,
      recurrenceConfig: resolvedConfig,
      estimatedMinutes: estimatedMinutes,
      subTasks: stepTitles
          .where((s) => s.trim().isNotEmpty)
          .map((s) => SubTask(id: _uuid.v4(), title: s.trim()))
          .toList(),
      createdAt: DateTime.now(),
    );
    _todos.insert(0, item);

    if (alsoCreateCalendarBlock && dueDate != null) {
      _events.add(
        CalendarEvent(
          id: 'local_evt_${_uuid.v4()}',
          title: item.title,
          description: item.notes.isNotEmpty
              ? item.notes
              : 'Scheduled via AuraDay To-Do Wizard',
          startTime: dueDate,
          endTime: dueDate.add(Duration(minutes: estimatedMinutes)),
          source: TaskSource.local,
        ),
      );
      await _persistEvents();
    }

    _refreshSmartReminders();
    notifyListeners();
    await _persistTodos();
    return item;
  }

  Future<void> updateTodo(TodoItem updated) async {
    final idx = _todos.indexWhere((t) => t.id == updated.id);
    if (idx == -1) return;
    _todos[idx] = updated;
    notifyListeners();
    await _persistTodos();
  }

  Future<void> toggleTodoCompleted(String id) async {
    final idx = _todos.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final current = _todos[idx];
    final nextDone = !current.isCompleted;
    _todos[idx] = current.copyWith(
      isCompleted: nextDone,
      completedAt: nextDone ? DateTime.now() : null,
      clearCompletedAt: !nextDone,
    );

    // Automatically spawn next occurrence for recurring tasks when ticked off
    if (nextDone && current.recurrenceConfig.isRecurring) {
      final baseDue = current.dueDate ?? DateTime.now();
      final nextDate = current.recurrenceConfig.nextOccurrence(baseDue);
      if (nextDate != null) {
        final nextRecurrence = current.recurrenceConfig.copyWith(
          completedOccurrences:
              current.recurrenceConfig.completedOccurrences + 1,
        );
        final nextTask = TodoItem(
          id: _uuid.v4(),
          title: current.title,
          notes: current.notes,
          listId: current.listId,
          isImportant: current.isImportant,
          inMyDay: _isSameDay(nextDate, DateTime.now()),
          dueDate: nextDate,
          reminderAt: current.reminderAt != null && current.dueDate != null
              ? nextDate.subtract(
                  current.dueDate!.difference(current.reminderAt!),
                )
              : null,
          priority: current.priority,
          recurrence: current.recurrence,
          recurrenceConfig: nextRecurrence,
          estimatedMinutes: current.estimatedMinutes,
          subTasks: current.subTasks
              .map((s) => SubTask(id: _uuid.v4(), title: s.title))
              .toList(),
          createdAt: DateTime.now(),
        );
        _todos.insert(0, nextTask);
      }
    }

    _refreshSmartReminders();
    notifyListeners();
    await _persistTodos();
  }

  Future<void> toggleTodoImportant(String id) async {
    final idx = _todos.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    _todos[idx] = _todos[idx].copyWith(isImportant: !_todos[idx].isImportant);
    notifyListeners();
    await _persistTodos();
  }

  Future<void> toggleSubTask(String todoId, String subTaskId) async {
    final idx = _todos.indexWhere((t) => t.id == todoId);
    if (idx == -1) return;
    final todo = _todos[idx];
    final updatedSteps = todo.subTasks
        .map((s) =>
            s.id == subTaskId ? s.copyWith(isCompleted: !s.isCompleted) : s)
        .toList();
    final allDone =
        updatedSteps.isNotEmpty && updatedSteps.every((s) => s.isCompleted);
    _todos[idx] = todo.copyWith(
      subTasks: updatedSteps,
      isCompleted: allDone ? true : todo.isCompleted,
      completedAt: allDone ? DateTime.now() : todo.completedAt,
    );
    notifyListeners();
    await _persistTodos();
  }

  Future<void> addSubTask(String todoId, String title) async {
    if (title.trim().isEmpty) return;
    final idx = _todos.indexWhere((t) => t.id == todoId);
    if (idx == -1) return;
    final todo = _todos[idx];
    final next = [
      ...todo.subTasks,
      SubTask(id: _uuid.v4(), title: title.trim()),
    ];
    _todos[idx] = todo.copyWith(subTasks: next);
    notifyListeners();
    await _persistTodos();
  }

  Future<void> removeSubTask(String todoId, String subTaskId) async {
    final idx = _todos.indexWhere((t) => t.id == todoId);
    if (idx == -1) return;
    final todo = _todos[idx];
    _todos[idx] = todo.copyWith(
      subTasks: todo.subTasks.where((s) => s.id != subTaskId).toList(),
    );
    notifyListeners();
    await _persistTodos();
  }

  Future<void> deleteTodo(String id) async {
    _todos.removeWhere((t) => t.id == id);
    if (_focusedTaskId == id) _focusedTaskId = null;
    notifyListeners();
    await _persistTodos();
  }

  Future<TodoListModel> createList(
    String name,
    String iconName,
    int colorValue,
  ) async {
    final list = TodoListModel(
      id: _uuid.v4(),
      name: name.trim(),
      iconName: iconName,
      colorValue: colorValue,
    );
    _lists.add(list);
    notifyListeners();
    await _storage.saveLists(_lists.map((l) => l.toJson()).toList());
    return list;
  }

  Future<void> deleteList(String listId) async {
    _lists.removeWhere((l) => l.id == listId && !l.isBuiltIn);
    _todos = _todos
        .map((t) => t.listId == listId ? t.copyWith(listId: 'personal') : t)
        .toList();
    notifyListeners();
    await _storage.saveLists(_lists.map((l) => l.toJson()).toList());
    await _persistTodos();
  }

  // --- Calendar & OAuth Sync ---

  Future<void> addCalendarEvent({
    required String title,
    String description = '',
    String location = '',
    required DateTime startTime,
    required DateTime endTime,
    TaskSource source = TaskSource.local,
    bool alsoAddToTodos = false,
  }) async {
    final evt = CalendarEvent(
      id: _uuid.v4(),
      title: title.trim(),
      description: description.trim(),
      location: location.trim(),
      startTime: startTime,
      endTime: endTime,
      source: source,
    );
    _events.add(evt);
    if (alsoAddToTodos) {
      await convertEventToTodo(evt);
    }
    notifyListeners();
    await _persistEvents();
  }

  Future<void> toggleCalendarEventCompleted(String eventId) async {
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx == -1) return;
    _events[idx] = _events[idx].copyWith(isCompleted: !_events[idx].isCompleted);
    notifyListeners();
    await _persistEvents();
  }

  Future<void> convertEventToTodo(CalendarEvent event) async {
    if (_todos.any((t) => t.externalId == event.id)) return;
    _todos.insert(
      0,
      TodoItem(
        id: _uuid.v4(),
        externalId: event.id,
        title: event.title,
        notes: [
          if (event.location.isNotEmpty) 'Location: ${event.location}',
          if (event.description.isNotEmpty) event.description,
        ].join('\n'),
        listId: 'from_calendars',
        inMyDay: _isSameDay(event.startTime, DateTime.now()),
        dueDate: event.startTime,
        source: event.source,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    await _persistTodos();
  }

  Future<void> syncCalendars() async {
    _isSyncingCalendar = true;
    notifyListeners();
    try {
      final result = await CalendarSyncService.syncAll(_oauth);
      final localEvents =
          _events.where((e) => e.source == TaskSource.local).toList();
      _events = [...localEvents, ...result.events];

      // Merge synced calendar tasks without overwriting user-completed states
      for (final incoming in result.scheduledTodos) {
        final existingIdx = _todos.indexWhere(
          (t) => t.id == incoming.id ||
              (incoming.externalId != null && t.externalId == incoming.externalId),
        );
        if (existingIdx == -1) {
          _todos.add(incoming);
        }
      }

      _oauth = _oauth.copyWith(lastSyncedAt: DateTime.now());
      _syncStatusMessage = result.message;
      await _persistEvents();
      await _persistTodos();
      await _storage.saveOAuth(_oauth.toJson());
    } finally {
      _isSyncingCalendar = false;
      notifyListeners();
    }
  }

  Future<void> updateOAuthConfig({
    bool? demoMode,
    String? googleClientId,
    String? outlookClientId,
  }) async {
    _oauth = _oauth.copyWith(
      demoMode: demoMode,
      googleClientId: googleClientId,
      outlookClientId: outlookClientId,
    );
    notifyListeners();
    await _storage.saveOAuth(_oauth.toJson());
    if (demoMode != null) {
      await syncCalendars();
    }
  }

  Future<bool> connectGoogleAccount() async {
    final result = await CalendarSyncService.signInGoogle(
      clientId: _oauth.googleClientId,
    );
    if (result == null) return false;
    _oauth = _oauth.copyWith(
      demoMode: false,
      googleConnected: true,
      googleAccessToken: result.accessToken,
      googleEmail: result.email,
    );
    notifyListeners();
    await _storage.saveOAuth(_oauth.toJson());
    await syncCalendars();
    return true;
  }

  Future<bool> connectOutlookAccount() async {
    final result = await CalendarSyncService.signInOutlook(
      clientId: _oauth.outlookClientId,
    );
    if (result == null) return false;
    _oauth = _oauth.copyWith(
      demoMode: false,
      outlookConnected: true,
      outlookAccessToken: result.accessToken,
      outlookEmail: result.email,
    );
    notifyListeners();
    await _storage.saveOAuth(_oauth.toJson());
    await syncCalendars();
    return true;
  }

  Future<void> disconnectAccount(TaskSource source) async {
    if (source == TaskSource.google) {
      _oauth = _oauth.copyWith(
        googleConnected: false,
        googleAccessToken: '',
        googleEmail: '',
      );
    } else if (source == TaskSource.outlook) {
      _oauth = _oauth.copyWith(
        outlookConnected: false,
        outlookAccessToken: '',
        outlookEmail: '',
      );
    }
    notifyListeners();
    await _storage.saveOAuth(_oauth.toJson());
  }

  // --- Weather ---

  Future<void> refreshWeather({
    String? city,
    double? latitude,
    double? longitude,
  }) async {
    _isLoadingWeather = true;
    notifyListeners();
    try {
      final fetched = await WeatherService.fetchWeather(
        city: city ?? _weather.city,
        latitude: latitude ?? _weather.latitude,
        longitude: longitude ?? _weather.longitude,
      );
      _weather = fetched;
      await _storage.saveWeather(_weather.toJson());
    } finally {
      _isLoadingWeather = false;
      notifyListeners();
    }
  }

  // --- Alarms & Morning Voice Briefing ---

  void _startAlarmClockTicker() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      final now = DateTime.now();
      final minuteKey =
          '${now.year}-${now.month}-${now.day}-${now.hour}:${now.minute}';
      if (_lastTriggeredAlarmMinuteKey != minuteKey) {
        for (final alarm in _alarms) {
          if (!alarm.enabled) continue;
          final matchesDay =
              alarm.weekdays.isEmpty || alarm.weekdays.contains(now.weekday);
          if (matchesDay &&
              alarm.hour == now.hour &&
              alarm.minute == now.minute) {
            _lastTriggeredAlarmMinuteKey = minuteKey;
            triggerAlarm(alarm);
            break;
          }
        }
      }
      // Dispatch any newly due cross-platform reminders (honoring Quiet Hours)
      for (final rem in _reminders) {
        if (rem.isDueNow && !_dispatchedReminderIds.contains(rem.id)) {
          _dispatchedReminderIds.add(rem.id);
          unawaited(
            ReminderService.notifyOsIfAllowed(
              reminder: rem,
              quietHours: _quietHours,
            ),
          );
          notifyListeners();
        }
      }
    });
  }

  void triggerAlarm(AlarmModel alarm) {
    _ringingAlarm = alarm;
    notifyListeners();
  }

  Future<void> dismissRingingAlarm({required bool playBriefing}) async {
    final alarm = _ringingAlarm;
    _ringingAlarm = null;
    notifyListeners();
    if (playBriefing && (alarm?.speakMorningBriefing ?? true)) {
      await speakMorningBriefing();
    }
  }

  void snoozeRingingAlarm() {
    _ringingAlarm = null;
    notifyListeners();
  }

  String get currentBriefingScript => voiceService.buildBriefingScript(
        config: _briefingConfig,
        weather: _weather,
        useFahrenheit: _useFahrenheit,
        todayEvents: todayEvents,
        todayTodos: myDayTodos,
      );

  Future<void> speakMorningBriefing() async {
    await voiceService.speakUnified(
      text: currentBriefingScript,
      settings: _voiceSettings,
    );
  }

  Future<void> stopMorningBriefing() => voiceService.stop();

  // --- Unified Assistant Voice System (Sita / Rabina / Utsav / Ram) ---

  Future<void> updateVoiceSettings(VoiceSystemSettings next) async {
    _voiceSettings = next;
    notifyListeners();
    await _storage.saveVoiceSettings(_voiceSettings.toJson());
    _scheduleCloudPush();
  }

  Future<void> selectVoiceProfile(String profileId) =>
      updateVoiceSettings(_voiceSettings.copyWith(selectedProfileId: profileId));

  Future<void> previewVoiceProfile(AuraVoiceProfile profile) =>
      voiceService.speakUnified(
        text: profile.previewSample,
        settings: _voiceSettings,
        overrideProfile: profile,
      );

  Future<void> speakText(String text) => voiceService.speakUnified(
        text: text,
        settings: _voiceSettings,
      );

  Future<void> replayLastSpoken() async {
    if (voiceService.lastSpokenText.isEmpty) return;
    await voiceService.speakUnified(
      text: voiceService.lastSpokenText,
      settings: _voiceSettings,
    );
  }

  Future<void> speakWeatherSummary() async {
    final unit = _useFahrenheit ? 'degrees Fahrenheit' : 'degrees Celsius';
    final text =
        'Weather update for ${_weather.city}: currently ${_weather.displayTemp(_useFahrenheit).round()} $unit '
        'and ${_weather.condition.toLowerCase()}, with a high of ${_weather.displayHigh(_useFahrenheit).round()} '
        'and a low of ${_weather.displayLow(_useFahrenheit).round()}. ${_weather.weatherAwareTip}';
    await speakText(text);
  }

  Future<void> speakCalendarSummary(DateTime day) async {
    final dayEvents = eventsForDay(day);
    final label = DateFormat('EEEE, MMMM d').format(day);
    if (dayEvents.isEmpty) {
      await speakText('Your calendar is completely clear on $label.');
      return;
    }
    final summary = dayEvents
        .take(5)
        .map((e) => '${e.title} at ${DateFormat('h:mm a').format(e.startTime)}')
        .join(', ');
    await speakText(
      'You have ${dayEvents.length} ${dayEvents.length == 1 ? 'event' : 'events'} on $label: $summary.',
    );
  }

  Future<void> speakReminder(ReminderItem reminder) => speakText(
        '${reminder.type.label} reminder: ${reminder.title}. ${reminder.body}',
      );

  Future<int> clearVoiceCache() => clearVoiceAudioCache();
  Future<int> voiceCacheFileCount() => getVoiceAudioCacheCount();

  List<DetectedSystemVoice> get detectedNativeVoices =>
      voiceService.detectedNativeVoices;

  Future<List<DetectedSystemVoice>> refreshDetectedNativeVoices() async {
    final list = await voiceService.discoverNativeVoices();
    notifyListeners();
    return list;
  }

  // --- Habits Pause / Resume & Calendar Edit / Delete ---

  Future<void> setHabitPaused(String habitId, bool paused) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    _habits[idx] = _habits[idx].copyWith(isPaused: paused);
    notifyListeners();
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> moveCalendarEvent(String eventId, DateTime newStart) async {
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx == -1) return;
    final evt = _events[idx];
    final duration = evt.endTime.difference(evt.startTime);
    _events[idx] = evt.copyWith(
      startTime: newStart,
      endTime: newStart.add(duration),
    );
    _refreshSmartReminders();
    notifyListeners();
    await _persistEvents();
  }

  Future<void> deleteCalendarEvent(String eventId) async {
    _events.removeWhere((e) => e.id == eventId);
    _refreshSmartReminders();
    notifyListeners();
    await _persistEvents();
  }

  // --- Voice Assistant Command Pipeline (STT -> Intent -> Execute -> Confirm) ---

  Future<String?> listenWithMicrophone({int timeoutSeconds = 6}) async {
    _isListeningForVoice = true;
    notifyListeners();
    try {
      return await captureLocalSpeechToText(timeoutSeconds: timeoutSeconds);
    } finally {
      _isListeningForVoice = false;
      notifyListeners();
    }
  }

  Future<VoiceCommandOutcome> executeVoiceCommand(
    String rawSpokenText, {
    bool speakConfirmation = true,
  }) async {
    final cmd = VoiceCommandParser.parse(rawSpokenText);
    String speech = '';
    bool ok = true;

    switch (cmd.intent) {
      case VoiceIntentType.createTask:
        final created = await addFullTodo(
          title: cmd.targetTitle.isEmpty ? rawSpokenText : cmd.targetTitle,
          dueDate: cmd.targetDate,
          priority: cmd.priority ?? TaskPriority.medium,
          recurrenceConfig: cmd.recurrence,
          inMyDay: cmd.targetDate == null ||
              _isSameDay(cmd.targetDate!, DateTime.now()),
        );
        final dueDesc = created.dueDate != null
            ? ' for ${DateFormat('EEEE, MMM d at h:mm a').format(created.dueDate!)}'
            : '';
        final recDesc = created.isRecurring
            ? ', repeating ${created.recurrenceSummary.toLowerCase()}'
            : '';
        speech = 'Got it. I created the task ${created.title}$dueDesc$recDesc.';

      case VoiceIntentType.completeTask:
        final match = _findMatchingTodo(cmd.targetTitle);
        if (match != null) {
          if (!match.isCompleted) await toggleTodoCompleted(match.id);
          speech = 'Done! I marked ${match.title} as complete.';
        } else {
          ok = false;
          speech =
              'I could not find an open task matching ${cmd.targetTitle}.';
        }

      case VoiceIntentType.deleteTask:
        final match = _findMatchingTodo(cmd.targetTitle);
        if (match != null) {
          await deleteTodo(match.id);
          speech = 'Deleted task ${match.title}.';
        } else {
          ok = false;
          speech = 'I could not find a task matching ${cmd.targetTitle}.';
        }

      case VoiceIntentType.rescheduleTask:
        final match = _findMatchingTodo(cmd.targetTitle);
        if (match != null && cmd.targetDate != null) {
          await updateTodo(match.copyWith(dueDate: cmd.targetDate));
          speech =
              'Rescheduled ${match.title} to ${DateFormat('EEEE, MMM d').format(cmd.targetDate!)}.';
        } else {
          ok = false;
          speech = 'I could not reschedule ${cmd.targetTitle}.';
        }

      case VoiceIntentType.prioritizeTask:
        final match = _findMatchingTodo(cmd.targetTitle);
        if (match != null && cmd.priority != null) {
          await updateTodo(
            match.copyWith(
              priority: cmd.priority,
              isImportant: cmd.priority == TaskPriority.urgent ||
                  cmd.priority == TaskPriority.high,
            ),
          );
          speech =
              'Updated ${match.title} to ${cmd.priority!.label} priority.';
        } else {
          ok = false;
          speech = 'I could not find a task matching ${cmd.targetTitle}.';
        }

      case VoiceIntentType.queryOverdueTasks:
        final now = DateTime.now();
        final overdue = _todos
            .where((t) =>
                !t.isCompleted &&
                t.dueDate != null &&
                t.dueDate!.isBefore(now))
            .toList();
        speech = overdue.isEmpty
            ? 'Great news! You have zero overdue tasks right now.'
            : 'You have ${overdue.length} overdue ${overdue.length == 1 ? 'task' : 'tasks'}, starting with ${overdue.first.title}.';

      case VoiceIntentType.createCalendarEvent:
        final start = cmd.targetDate ?? DateTime.now().add(const Duration(hours: 2));
        await addCalendarEvent(
          title: cmd.targetTitle.isEmpty ? 'Scheduled Event' : cmd.targetTitle,
          startTime: start,
          endTime: start.add(const Duration(hours: 1)),
        );
        speech =
            'Scheduled ${cmd.targetTitle} on ${DateFormat('EEEE, MMM d at h:mm a').format(start)}.';

      case VoiceIntentType.moveCalendarEvent:
        final evt = _findMatchingEvent(cmd.targetTitle);
        if (evt != null && cmd.targetDate != null) {
          final target = DateTime(
            cmd.targetDate!.year,
            cmd.targetDate!.month,
            cmd.targetDate!.day,
            evt.startTime.hour,
            evt.startTime.minute,
          );
          await moveCalendarEvent(evt.id, target);
          speech =
              'Moved ${evt.title} to ${DateFormat('EEEE, MMM d at h:mm a').format(target)}.';
        } else {
          ok = false;
          speech =
              'I could not find a calendar event matching ${cmd.targetTitle}.';
        }

      case VoiceIntentType.deleteCalendarEvent:
        final evt = _findMatchingEvent(cmd.targetTitle);
        if (evt != null) {
          await deleteCalendarEvent(evt.id);
          speech = 'Removed ${evt.title} from your calendar.';
        } else {
          ok = false;
          speech = 'I could not find a calendar event matching ${cmd.targetTitle}.';
        }

      case VoiceIntentType.viewScheduleToday:
        final list = todayEvents;
        if (list.isEmpty) {
          speech = 'You have no meetings or events scheduled for today.';
        } else {
          final items = list
              .take(4)
              .map((e) => '${e.title} at ${DateFormat('h:mm a').format(e.startTime)}')
              .join(', ');
          speech = 'Today you have ${list.length} ${list.length == 1 ? 'event' : 'events'}: $items.';
        }

      case VoiceIntentType.viewScheduleTomorrow:
        final tmr = DateTime.now().add(const Duration(days: 1));
        final list = eventsForDay(tmr);
        if (list.isEmpty) {
          speech = 'Your calendar is clear tomorrow.';
        } else {
          final items = list
              .take(4)
              .map((e) => '${e.title} at ${DateFormat('h:mm a').format(e.startTime)}')
              .join(', ');
          speech = 'Tomorrow you have ${list.length} ${list.length == 1 ? 'event' : 'events'}: $items.';
        }

      case VoiceIntentType.createHabit:
        final title = cmd.targetTitle.isEmpty ? 'Daily Habit' : cmd.targetTitle;
        await addHabit(title, 'fitness');
        speech = 'Created a new habit for $title.';

      case VoiceIntentType.completeHabit:
        final h = _findMatchingHabit(cmd.targetTitle);
        if (h != null) {
          if (!h.isDoneOn(DateTime.now())) await toggleHabitToday(h.id);
          speech = 'Checked in on your ${h.title} habit! Keep the streak going.';
        } else {
          ok = false;
          speech = 'I could not find a habit matching ${cmd.targetTitle}.';
        }

      case VoiceIntentType.pauseHabit:
        final h = _findMatchingHabit(cmd.targetTitle);
        if (h != null) {
          await setHabitPaused(h.id, true);
          speech = 'Paused your ${h.title} habit until you resume it.';
        } else {
          ok = false;
          speech = 'I could not find a habit matching ${cmd.targetTitle}.';
        }

      case VoiceIntentType.resumeHabit:
        final h = _findMatchingHabit(cmd.targetTitle);
        if (h != null) {
          await setHabitPaused(h.id, false);
          speech = 'Resumed your ${h.title} habit.';
        } else {
          ok = false;
          speech = 'I could not find a habit matching ${cmd.targetTitle}.';
        }

      case VoiceIntentType.viewHabitProgress:
        final active = _habits.where((h) => !h.isPaused).toList();
        final doneCount = active.where((h) => h.isDoneOn(DateTime.now())).length;
        speech =
            'You have completed $doneCount of ${active.length} active habits today, with a top streak of $topHabitStreak days.';

      case VoiceIntentType.createReminder:
        final when = cmd.targetDate ?? DateTime.now().add(const Duration(hours: 1));
        await addCustomReminder(
          title: cmd.targetTitle.isEmpty ? 'Reminder' : cmd.targetTitle,
          type: ReminderType.task,
          scheduledAt: when,
        );
        speech =
            'I will remind you to ${cmd.targetTitle} at ${DateFormat('h:mm a').format(when)}.';

      case VoiceIntentType.deleteReminder:
        final matches = _reminders.where(
          (r) => r.title.toLowerCase().contains(cmd.targetTitle.toLowerCase()),
        );
        if (matches.isNotEmpty) {
          await dismissReminder(matches.first.id);
          speech = 'Removed reminder ${matches.first.title}.';
        } else {
          ok = false;
          speech = 'I could not find a reminder matching ${cmd.targetTitle}.';
        }

      case VoiceIntentType.aiPlanWeek:
        final r = await runAiAction(AiActionType.planMyWeek,
            userInput: cmd.targetTitle, speakResponse: false);
        speech = r.text;

      case VoiceIntentType.aiPlanDay:
        final r = await runAiAction(AiActionType.suggestPriorities,
            userInput: 'Plan my day', speakResponse: false);
        speech = r.text;

      case VoiceIntentType.aiBreakProject:
        final r = await runAiAction(AiActionType.breakProjectIntoTasks,
            userInput: cmd.targetTitle, speakResponse: false);
        speech = r.text;

      case VoiceIntentType.aiStudySchedule:
        final r = await runAiAction(AiActionType.generateStudySchedule,
            userInput: cmd.targetTitle, speakResponse: false);
        speech = r.text;

      case VoiceIntentType.aiSuggestPriorities:
        final r = await runAiAction(AiActionType.suggestPriorities,
            speakResponse: false);
        speech = r.text;

      case VoiceIntentType.aiSummarizeTomorrow:
        final r = await runAiAction(AiActionType.summarizeTomorrowsAgenda,
            speakResponse: false);
        speech = r.text;

      case VoiceIntentType.readWeather:
        final unit = _useFahrenheit ? 'degrees Fahrenheit' : 'degrees Celsius';
        speech =
            'In ${_weather.city}, it is ${_weather.displayTemp(_useFahrenheit).round()} $unit and ${_weather.condition.toLowerCase()}. ${_weather.weatherAwareTip}';

      case VoiceIntentType.readMorningBriefing:
        speech = currentBriefingScript;

      case VoiceIntentType.unknown:
        ok = false;
        speech =
            'I heard "$rawSpokenText". Try saying "Create a task", "Remind me to...", "What meetings do I have today?", or "Plan my week".';
    }

    final outcome = VoiceCommandOutcome(
      command: cmd,
      confirmationSpeech: speech,
      succeeded: ok,
    );
    _lastVoiceCommandOutcome = outcome;
    notifyListeners();

    if (speakConfirmation) {
      await speakText(speech);
    }
    return outcome;
  }

  TodoItem? _findMatchingTodo(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final t in _todos) {
      if (t.title.toLowerCase().contains(q)) return t;
    }
    // Fuzzy word overlap fallback (e.g. "grocery shopping" -> "groceries")
    final words = q.split(RegExp(r'\s+')).where((w) => w.length >= 4).toList();
    for (final t in _todos) {
      final tl = t.title.toLowerCase();
      final listMatch = _lists
          .where((l) => l.id == t.listId)
          .any((l) => words.any((w) => l.name.toLowerCase().contains(w.substring(0, 4))));
      if (words.any((w) => tl.contains(w.substring(0, 4))) || listMatch) {
        return t;
      }
    }
    return null;
  }

  CalendarEvent? _findMatchingEvent(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final e in _events) {
      if (e.title.toLowerCase().contains(q)) return e;
    }
    final words = q.split(RegExp(r'\s+')).where((w) => w.length >= 4).toList();
    for (final e in _events) {
      if (words.any((w) => e.title.toLowerCase().contains(w))) return e;
    }
    return null;
  }

  HabitItem? _findMatchingHabit(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final h in _habits) {
      if (h.title.toLowerCase().contains(q)) return h;
    }
    return null;
  }

  Future<void> saveAlarm(AlarmModel alarm) async {
    final idx = _alarms.indexWhere((a) => a.id == alarm.id);
    if (idx == -1) {
      _alarms.add(alarm);
    } else {
      _alarms[idx] = alarm;
    }
    notifyListeners();
    await _storage.saveAlarms(_alarms.map((a) => a.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> toggleAlarm(String id) async {
    final idx = _alarms.indexWhere((a) => a.id == id);
    if (idx == -1) return;
    _alarms[idx] = _alarms[idx].copyWith(enabled: !_alarms[idx].enabled);
    notifyListeners();
    await _storage.saveAlarms(_alarms.map((a) => a.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> deleteAlarm(String id) async {
    _alarms.removeWhere((a) => a.id == id);
    notifyListeners();
    await _storage.saveAlarms(_alarms.map((a) => a.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> updateBriefingConfig(MorningBriefingConfig updated) async {
    _briefingConfig = updated;
    notifyListeners();
    await _storage.saveBriefing(_briefingConfig.toJson());
    _scheduleCloudPush();
  }

  // --- Habits & Streaks ---

  Future<void> toggleHabitToday(String habitId) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    _habits[idx] = _habits[idx].toggleDate(DateTime.now());
    notifyListeners();
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> addHabit(String title, String iconName) async {
    if (title.trim().isEmpty) return;
    _habits.add(
      HabitItem(id: _uuid.v4(), title: title.trim(), iconName: iconName),
    );
    notifyListeners();
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> deleteHabit(String habitId) async {
    _habits.removeWhere((h) => h.id == habitId);
    notifyListeners();
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    _scheduleCloudPush();
  }

  // --- Built-in Pomodoro Focus Timer ---

  void setFocusPhase(FocusPhase phase, {int? customMinutes}) {
    _focusTimer?.cancel();
    _isFocusRunning = false;
    _focusPhase = phase;
    final mins = customMinutes ??
        switch (phase) {
          FocusPhase.focus => 25,
          FocusPhase.shortBreak => 5,
          FocusPhase.longBreak => 15,
        };
    _focusDurationSeconds = mins * 60;
    _focusRemainingSeconds = _focusDurationSeconds;
    notifyListeners();
  }

  void bindTaskToFocus(TodoItem? task) {
    _focusedTaskId = task?.id;
    if (task != null && !_isFocusRunning) {
      final mins = task.estimatedMinutes.clamp(5, 90);
      _focusPhase = FocusPhase.focus;
      _focusDurationSeconds = mins * 60;
      _focusRemainingSeconds = _focusDurationSeconds;
    }
    notifyListeners();
  }

  void toggleFocusTimer() {
    if (_isFocusRunning) {
      _focusTimer?.cancel();
      _isFocusRunning = false;
      notifyListeners();
      return;
    }
    _isFocusRunning = true;
    notifyListeners();
    _focusTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_focusRemainingSeconds <= 1) {
        timer.cancel();
        _isFocusRunning = false;
        _focusRemainingSeconds = 0;
        if (_focusPhase == FocusPhase.focus) {
          _completedFocusSessionsToday++;
          unawaited(_persistPrefs());
        }
        notifyListeners();
      } else {
        _focusRemainingSeconds--;
        notifyListeners();
      }
    });
  }

  void resetFocusTimer() {
    _focusTimer?.cancel();
    _isFocusRunning = false;
    _focusRemainingSeconds = _focusDurationSeconds;
    notifyListeners();
  }

  // --- Theme & Preferences ---

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _persistPrefs();
  }

  Future<void> setDynamicAtmosphere(bool value) async {
    _dynamicAtmosphere = value;
    notifyListeners();
    await _persistPrefs();
  }

  Future<void> setManualAtmosphere(AuraAtmosphere atmosphere) async {
    _manualAtmosphere = atmosphere;
    _dynamicAtmosphere = false;
    notifyListeners();
    await _persistPrefs();
  }

  Future<void> setUseFahrenheit(bool value) async {
    _useFahrenheit = value;
    notifyListeners();
    await _persistPrefs();
  }

  Future<void> _persistTodos() async {
    await _storage.saveTodos(_todos.map((t) => t.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> _persistEvents() async {
    await _storage.saveEvents(_events.map((e) => e.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> _persistPrefs() async {
    await _storage.savePrefs({
      'themeMode': _themeMode.name,
      'dynamicAtmosphere': _dynamicAtmosphere,
      'manualAtmosphere': _manualAtmosphere.name,
      'useFahrenheit': _useFahrenheit,
      'focusSessions': _completedFocusSessionsToday,
      'autoCloudSync': _autoCloudSync,
    });
    _scheduleCloudPush();
  }

  // --- Gmail Profile & Multi-Device Google Drive Cloud Sync ---

  Future<void> completeWelcomeOffline() async {
    _hasCompletedWelcome = true;
    notifyListeners();
    await _storage.setOnboardingDone(true);
  }

  Future<void> setAutoCloudSync(bool enabled) async {
    _autoCloudSync = enabled;
    notifyListeners();
    await _persistPrefs();
  }

  CloudSyncSnapshot _buildLocalSnapshot() => CloudSyncSnapshot(
        updatedAt: DateTime.now(),
        lists: _lists,
        todos: _todos,
        localEvents: _events.where((e) => e.source == TaskSource.local).toList(),
        alarms: _alarms,
        habits: _habits,
        briefingConfig: _briefingConfig,
        prefs: {
          'themeMode': _themeMode.name,
          'dynamicAtmosphere': _dynamicAtmosphere,
          'manualAtmosphere': _manualAtmosphere.name,
          'useFahrenheit': _useFahrenheit,
          'focusSessions': _completedFocusSessionsToday,
          'autoCloudSync': _autoCloudSync,
        },
        weatherLocation: {
          'city': _weather.city,
          'latitude': _weather.latitude,
          'longitude': _weather.longitude,
        },
      );

  Future<void> _applyMergedSnapshot(CloudSyncSnapshot merged) async {
    if (merged.lists.isNotEmpty) _lists = merged.lists;
    if (merged.todos.isNotEmpty) _todos = merged.todos;
    final externalEvents =
        _events.where((e) => e.source != TaskSource.local).toList();
    _events = [...merged.localEvents, ...externalEvents];
    if (merged.alarms.isNotEmpty) _alarms = merged.alarms;
    if (merged.habits.isNotEmpty) _habits = merged.habits;
    _briefingConfig = merged.briefingConfig;

    final p = merged.prefs;
    if (p['themeMode'] is String) {
      _themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == p['themeMode'],
        orElse: () => _themeMode,
      );
    }
    if (p['dynamicAtmosphere'] is bool) {
      _dynamicAtmosphere = p['dynamicAtmosphere'] as bool;
    }
    if (p['manualAtmosphere'] is String) {
      _manualAtmosphere = AuraAtmosphere.values.firstWhere(
        (a) => a.name == p['manualAtmosphere'],
        orElse: () => _manualAtmosphere,
      );
    }
    if (p['useFahrenheit'] is bool) {
      _useFahrenheit = p['useFahrenheit'] as bool;
    }

    await _storage.saveLists(_lists.map((l) => l.toJson()).toList());
    await _storage.saveTodos(_todos.map((t) => t.toJson()).toList());
    await _storage.saveEvents(_events.map((e) => e.toJson()).toList());
    await _storage.saveAlarms(_alarms.map((a) => a.toJson()).toList());
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    await _storage.saveBriefing(_briefingConfig.toJson());
    await _storage.savePrefs({
      'themeMode': _themeMode.name,
      'dynamicAtmosphere': _dynamicAtmosphere,
      'manualAtmosphere': _manualAtmosphere.name,
      'useFahrenheit': _useFahrenheit,
      'focusSessions': _completedFocusSessionsToday,
      'autoCloudSync': _autoCloudSync,
    });
  }

  void _scheduleCloudPush() {
    if (!_userProfile.isSignedIn || !_autoCloudSync) return;
    _cloudSyncDebounce?.cancel();
    _cloudSyncDebounce = Timer(const Duration(seconds: 2), () {
      unawaited(syncCloudNow(silent: true));
    });
  }

  Future<GoogleAuthResult> signInWithGmailDetailed() async {
    _isCloudSyncing = true;
    _cloudSyncStatus = 'Waiting for Google sign-in...';
    notifyListeners();

    try {
      final result = await GoogleCloudSyncService.signInWithGoogle(
        clientId: _oauth.googleClientId,
      );

      if (!result.isSuccess) {
        _cloudSyncStatus = result.friendlyMessage ?? 'Google sign-in not completed';
        notifyListeners();
        return result;
      }

      _userProfile = result.profile!;
      _googleVerification = result.verification;
      _hasCompletedWelcome = true;
      _onboardingProgress = _onboardingProgress.copyWith(completed: true);
      await _storage.setOnboardingDone(true);
      await _storage.saveOnboardingProgress(_onboardingProgress.toJson());
      await _storage.saveUserProfile(_userProfile.toJson());

      if (_briefingConfig.greetingName == 'there' &&
          _userProfile.firstName.isNotEmpty) {
        _briefingConfig = _briefingConfig.copyWith(
          greetingName: _userProfile.firstName,
        );
        await _storage.saveBriefing(_briefingConfig.toJson());
      }

      _oauth = _oauth.copyWith(
        demoMode: false,
        googleConnected: true,
        googleAccessToken: _userProfile.accessToken,
        googleEmail: _userProfile.email,
      );
      await _storage.saveOAuth(_oauth.toJson());

      notifyListeners();

      await syncCloudNow(silent: false);
      unawaited(syncCalendars());
      return result;
    } finally {
      _isCloudSyncing = false;
      notifyListeners();
    }
  }

  Future<String?> signInWithGmail() async {
    final result = await signInWithGmailDetailed();
    return result.isSuccess ? null : result.friendlyMessage;
  }

  Future<GoogleAccessVerification?> verifyGoogleConnectionNow() async {
    final token = _userProfile.accessToken.isNotEmpty
        ? _userProfile.accessToken
        : _oauth.googleAccessToken;
    if (token.isEmpty) return null;
    final v = await GoogleCloudSyncService.verifyGoogleAccess(token);
    _googleVerification = v;
    notifyListeners();
    return v;
  }

  // --- 8-Step Resumable First-Run Onboarding ---

  Future<void> updateOnboardingProgress(OnboardingProgress next) async {
    _onboardingProgress = next;
    if (next.completed) {
      _hasCompletedWelcome = true;
      await _storage.setOnboardingDone(true);
    }
    notifyListeners();
    await _storage.saveOnboardingProgress(_onboardingProgress.toJson());
  }

  Future<void> reopenOnboardingWizard() async {
    _hasCompletedWelcome = false;
    _onboardingProgress = _onboardingProgress.copyWith(completed: false);
    notifyListeners();
    await _storage.setOnboardingDone(false);
    await _storage.saveOnboardingProgress(_onboardingProgress.toJson());
  }

  // --- Calendar Wizard: ICS Import & Calendar Colors ---

  Future<int> importIcsCalendar(String icsText) async {
    final parsed = IcsImportService.parseIcs(icsText);
    if (parsed.isEmpty) return 0;
    _events.addAll(parsed);
    _refreshSmartReminders();
    notifyListeners();
    await _persistEvents();
    return parsed.length;
  }

  Future<void> updateCalendarColors(CalendarColorPrefs colors) async {
    _calendarColors = colors;
    notifyListeners();
    await _storage.saveCalendarColors(_calendarColors.toJson());
  }

  // --- Cross-Platform Reminder System & Quiet Hours ---

  void _refreshSmartReminders() {
    _reminders = ReminderService.syncSmartReminders(
      existing: _reminders,
      todos: _todos,
      events: _events,
      habits: _habits,
      alarms: _alarms,
      quietHours: _quietHours,
    );
  }

  Future<void> addCustomReminder({
    required String title,
    String body = '',
    required ReminderType type,
    required DateTime scheduledAt,
  }) async {
    final adjusted = ReminderService.smartScheduleTime(
      proposed: scheduledAt,
      type: type,
      quietHours: _quietHours,
    );
    _reminders.add(
      ReminderItem(
        id: _uuid.v4(),
        title: title.trim(),
        body: body.trim(),
        type: type,
        scheduledAt: adjusted,
      ),
    );
    _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> snoozeReminder(String id, Duration duration) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final rem = _reminders[idx];
    final nextTime = ReminderService.smartScheduleTime(
      proposed: DateTime.now().add(duration),
      type: rem.type,
      quietHours: _quietHours,
    );
    _reminders[idx] = rem.copyWith(
      scheduledAt: nextTime,
      snoozeCount: rem.snoozeCount + 1,
    );
    _dispatchedReminderIds.remove(id);
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> completeReminder(String id) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final rem = _reminders[idx];
    _reminders[idx] = rem.copyWith(isCompleted: true);
    if (rem.linkedEntityId != null) {
      if (rem.linkedEntityId!.startsWith('task_')) {
        await toggleTodoCompleted(rem.linkedEntityId!.substring(5));
      } else if (rem.linkedEntityId!.startsWith('evt_')) {
        await toggleCalendarEventCompleted(rem.linkedEntityId!.substring(4));
      }
    }
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> dismissReminder(String id) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    _reminders[idx] = _reminders[idx].copyWith(isDismissed: true);
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> updateQuietHours(QuietHoursConfig config) async {
    _quietHours = config;
    _refreshSmartReminders();
    notifyListeners();
    await _storage.saveQuietHours(_quietHours.toJson());
  }

  // --- Multi-Provider AI Assistant ---

  Future<void> updateAiSettings(AiSettings next) async {
    _aiSettings = next;
    notifyListeners();
    await _storage.saveAiSettings(_aiSettings.toJson());
  }

  Future<AiAssistantResponse> runAiAction(
    AiActionType action, {
    String userInput = '',
    bool speakResponse = true,
  }) async {
    _isAiBusy = true;
    notifyListeners();
    try {
      final resp = await AiAssistantService.runAction(
        action: action,
        userInput: userInput,
        settings: _aiSettings,
        privacyMode: _voiceSettings.privacyMode,
        todos: _todos,
        events: _events,
        habits: _habits,
      );
      _lastAiResponse = resp;
      _aiSettings = _aiSettings.copyWith(
        totalRequests: _aiSettings.totalRequests + 1,
        estimatedTokensUsed:
            _aiSettings.estimatedTokensUsed + resp.estimatedTokens,
        lastUsedAt: DateTime.now(),
      );
      await _storage.saveAiSettings(_aiSettings.toJson());
      if (speakResponse &&
          _voiceSettings.aiVoiceEnabled &&
          !_voiceSettings.aiMuted) {
        unawaited(speakText(resp.text));
      }
      return resp;
    } finally {
      _isAiBusy = false;
      notifyListeners();
    }
  }

  Future<int> applyAiSuggestedTasks(List<AiSuggestedTask> suggested) async {
    int count = 0;
    final now = DateTime.now();
    for (final s in suggested) {
      await addFullTodo(
        title: s.title,
        priority: s.priority,
        dueDate: DateTime(now.year, now.month, now.day, 10, 0)
            .add(Duration(days: s.daysFromNow)),
        recurrenceConfig: s.recurrence,
        stepTitles: s.subtasks,
        inMyDay: s.daysFromNow == 0,
      );
      count++;
    }
    return count;
  }

  // --- GitHub Releases Auto-Update Checker ---

  Future<AppUpdateInfo?> checkForAppUpdates() async {
    final info = await UpdateService.checkForUpdate();
    if (info != null) {
      _availableUpdate = info;
      notifyListeners();
    }
    return info;
  }

  Future<bool> syncCloudNow({bool silent = false}) async {
    if (!_userProfile.isSignedIn) return false;
    if (!silent) {
      _isCloudSyncing = true;
      _cloudSyncStatus = 'Syncing across devices...';
      notifyListeners();
    }

    try {
      if (_userProfile.isTokenExpired) {
        final refreshed = await GoogleCloudSyncService.refreshAccessToken(
          profile: _userProfile,
          clientId: _oauth.googleClientId,
        );
        if (refreshed != null) {
          _userProfile = refreshed;
          await _storage.saveUserProfile(_userProfile.toJson());
        }
      }

      final local = _buildLocalSnapshot();
      final remote = await GoogleCloudSyncService.pullCloudSnapshot(
        _userProfile.accessToken,
      );

      final merged = remote != null
          ? GoogleCloudSyncService.mergeSnapshots(local: local, remote: remote)
          : local;

      if (remote != null) {
        await _applyMergedSnapshot(merged);
      }

      final pushed = await GoogleCloudSyncService.pushCloudSnapshot(
        accessToken: _userProfile.accessToken,
        snapshot: merged,
      );

      if (pushed) {
        _userProfile = _userProfile.copyWith(lastCloudSyncAt: DateTime.now());
        await _storage.saveUserProfile(_userProfile.toJson());
        _cloudSyncStatus = 'Cloud synced · Google Drive';
      } else {
        _cloudSyncStatus = 'Saved locally · Will retry cloud sync';
      }
      return pushed;
    } catch (_) {
      _cloudSyncStatus = 'Saved locally · Offline';
      return false;
    } finally {
      _isCloudSyncing = false;
      notifyListeners();
    }
  }

  Future<void> signOutGmail() async {
    _cloudSyncDebounce?.cancel();
    _userProfile = const UserProfile();
    _cloudSyncStatus = 'Signed out · Local device only';
    _oauth = _oauth.copyWith(
      googleConnected: false,
      googleAccessToken: '',
      googleEmail: '',
    );
    await _storage.saveUserProfile(_userProfile.toJson());
    await _storage.saveOAuth(_oauth.toJson());
    notifyListeners();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _focusTimer?.cancel();
    _cloudSyncDebounce?.cancel();
    voiceService.onSpeakingStateChanged = null;
    unawaited(voiceService.stop());
    super.dispose();
  }
}
