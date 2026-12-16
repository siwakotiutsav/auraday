enum ReminderType {
  task,
  meeting,
  habit,
  focusSessionStart,
  morningBriefing,
  dailyPlanning,
}

extension ReminderTypeX on ReminderType {
  String get label => switch (this) {
        ReminderType.task => 'Task Reminder',
        ReminderType.meeting => 'Meeting Reminder',
        ReminderType.habit => 'Habit Reminder',
        ReminderType.focusSessionStart => 'Focus Session Start',
        ReminderType.morningBriefing => 'Morning Briefing',
        ReminderType.dailyPlanning => 'Daily Planning',
      };
}

enum ExecutionPrivacyMode { localOnly, hybrid, cloudEnhanced }

extension ExecutionPrivacyModeX on ExecutionPrivacyMode {
  String get label => switch (this) {
        ExecutionPrivacyMode.localOnly => 'Local Only',
        ExecutionPrivacyMode.hybrid => 'Hybrid (Recommended)',
        ExecutionPrivacyMode.cloudEnhanced => 'Cloud Enhanced',
      };

  String get explanation => switch (this) {
        ExecutionPrivacyMode.localOnly =>
            'Keeps all planning on-device using Koshira\'s local planner or local Ollama. Cloud AI calls are blocked.',
        ExecutionPrivacyMode.hybrid =>
            'Local-first productivity data with optional Cloud AI (Gemini / OpenRouter / OpenAI) when configured.',
        ExecutionPrivacyMode.cloudEnhanced =>
            'Full Cloud AI productivity planning while keeping your tasks and calendars strictly in your own accounts.',
      };
}

class MinimalPermissionsConfig {
  final bool notificationsEnabled;
  final bool remindersEnabled;
  final bool alarmsEnabled;
  final bool calendarIntegrationEnabled;
  final bool optionalLocationForWeather;

  /// Strictly opt-in: NEVER requested automatically on first run.
  /// Only requested on-demand when the user enables Voice Activation / Push-to-Talk.
  final bool microphoneEnabled;
  final bool speechRecognitionEnabled;

  const MinimalPermissionsConfig({
    this.notificationsEnabled = true,
    this.remindersEnabled = true,
    this.alarmsEnabled = true,
    this.calendarIntegrationEnabled = false,
    this.optionalLocationForWeather = false,
    this.microphoneEnabled = false,
    this.speechRecognitionEnabled = false,
  });

  MinimalPermissionsConfig copyWith({
    bool? notificationsEnabled,
    bool? remindersEnabled,
    bool? alarmsEnabled,
    bool? calendarIntegrationEnabled,
    bool? optionalLocationForWeather,
    bool? microphoneEnabled,
    bool? speechRecognitionEnabled,
  }) =>
      MinimalPermissionsConfig(
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
        remindersEnabled: remindersEnabled ?? this.remindersEnabled,
        alarmsEnabled: alarmsEnabled ?? this.alarmsEnabled,
        calendarIntegrationEnabled:
            calendarIntegrationEnabled ?? this.calendarIntegrationEnabled,
        optionalLocationForWeather:
            optionalLocationForWeather ?? this.optionalLocationForWeather,
        microphoneEnabled: microphoneEnabled ?? this.microphoneEnabled,
        speechRecognitionEnabled:
            speechRecognitionEnabled ?? this.speechRecognitionEnabled,
      );

  Map<String, dynamic> toJson() => {
        'notificationsEnabled': notificationsEnabled,
        'remindersEnabled': remindersEnabled,
        'alarmsEnabled': alarmsEnabled,
        'calendarIntegrationEnabled': calendarIntegrationEnabled,
        'optionalLocationForWeather': optionalLocationForWeather,
        'microphoneEnabled': microphoneEnabled,
        'speechRecognitionEnabled': speechRecognitionEnabled,
      };

  factory MinimalPermissionsConfig.fromJson(Map<String, dynamic> json) =>
      MinimalPermissionsConfig(
        notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
        remindersEnabled: json['remindersEnabled'] as bool? ?? true,
        alarmsEnabled: json['alarmsEnabled'] as bool? ?? true,
        calendarIntegrationEnabled:
            json['calendarIntegrationEnabled'] as bool? ?? false,
        optionalLocationForWeather:
            json['optionalLocationForWeather'] as bool? ?? false,
        microphoneEnabled: json['microphoneEnabled'] as bool? ?? false,
        speechRecognitionEnabled:
            json['speechRecognitionEnabled'] as bool? ?? false,
      );
}

class ReminderItem {
  final String id;
  final String title;
  final String body;
  final ReminderType type;
  final DateTime scheduledAt;
  final bool isCompleted;
  final bool isDismissed;
  final String? linkedEntityId;
  final int snoozeCount;

  const ReminderItem({
    required this.id,
    required this.title,
    this.body = '',
    required this.type,
    required this.scheduledAt,
    this.isCompleted = false,
    this.isDismissed = false,
    this.linkedEntityId,
    this.snoozeCount = 0,
  });

  bool get isDueNow =>
      !isCompleted && !isDismissed && !scheduledAt.isAfter(DateTime.now());

  ReminderItem copyWith({
    String? id,
    String? title,
    String? body,
    ReminderType? type,
    DateTime? scheduledAt,
    bool? isCompleted,
    bool? isDismissed,
    String? linkedEntityId,
    int? snoozeCount,
  }) =>
      ReminderItem(
        id: id ?? this.id,
        title: title ?? this.title,
        body: body ?? this.body,
        type: type ?? this.type,
        scheduledAt: scheduledAt ?? this.scheduledAt,
        isCompleted: isCompleted ?? this.isCompleted,
        isDismissed: isDismissed ?? this.isDismissed,
        linkedEntityId: linkedEntityId ?? this.linkedEntityId,
        snoozeCount: snoozeCount ?? this.snoozeCount,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'type': type.name,
        'scheduledAt': scheduledAt.toIso8601String(),
        'isCompleted': isCompleted,
        'isDismissed': isDismissed,
        'linkedEntityId': linkedEntityId,
        'snoozeCount': snoozeCount,
      };

  factory ReminderItem.fromJson(Map<String, dynamic> json) => ReminderItem(
        id: json['id'] as String,
        title: json['title'] as String,
        body: json['body'] as String? ?? '',
        type: ReminderType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => ReminderType.task,
        ),
        scheduledAt: DateTime.parse(json['scheduledAt'] as String),
        isCompleted: json['isCompleted'] as bool? ?? false,
        isDismissed: json['isDismissed'] as bool? ?? false,
        linkedEntityId: json['linkedEntityId'] as String?,
        snoozeCount: json['snoozeCount'] as int? ?? 0,
      );
}

class QuietHoursConfig {
  final bool enabled;
  final int startHour; // e.g. 22 (10 PM)
  final int startMinute;
  final int endHour; // e.g. 7 (7 AM)
  final int endMinute;
  final bool allowMorningBriefing;

  const QuietHoursConfig({
    this.enabled = true,
    this.startHour = 22,
    this.startMinute = 0,
    this.endHour = 7,
    this.endMinute = 0,
    this.allowMorningBriefing = true,
  });

  bool isQuietAt(DateTime time) {
    if (!enabled) return false;
    final mins = time.hour * 60 + time.minute;
    final start = startHour * 60 + startMinute;
    final end = endHour * 60 + endMinute;
    if (start < end) {
      return mins >= start && mins < end;
    }
    // Wraps overnight (e.g. 22:00 -> 07:00)
    return mins >= start || mins < end;
  }

  DateTime nextActiveTime(DateTime from) {
    if (!isQuietAt(from)) return from;
    var wake = DateTime(from.year, from.month, from.day, endHour, endMinute);
    if (!wake.isAfter(from)) {
      wake = wake.add(const Duration(days: 1));
    }
    return wake;
  }

  QuietHoursConfig copyWith({
    bool? enabled,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
    bool? allowMorningBriefing,
  }) =>
      QuietHoursConfig(
        enabled: enabled ?? this.enabled,
        startHour: startHour ?? this.startHour,
        startMinute: startMinute ?? this.startMinute,
        endHour: endHour ?? this.endHour,
        endMinute: endMinute ?? this.endMinute,
        allowMorningBriefing:
            allowMorningBriefing ?? this.allowMorningBriefing,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
        'allowMorningBriefing': allowMorningBriefing,
      };

  factory QuietHoursConfig.fromJson(Map<String, dynamic> json) =>
      QuietHoursConfig(
        enabled: json['enabled'] as bool? ?? true,
        startHour: json['startHour'] as int? ?? 22,
        startMinute: json['startMinute'] as int? ?? 0,
        endHour: json['endHour'] as int? ?? 7,
        endMinute: json['endMinute'] as int? ?? 0,
        allowMorningBriefing: json['allowMorningBriefing'] as bool? ?? true,
      );
}

enum AiProviderType { gemini, openrouter, openai, ollama, localNpu }

extension AiProviderTypeX on AiProviderType {
  String get label => switch (this) {
        AiProviderType.gemini => 'Google Gemini (Best Free Tier)',
        AiProviderType.openrouter => 'OpenRouter (Free & Paid Models)',
        AiProviderType.openai => 'OpenAI (Low-Cost Cloud)',
        AiProviderType.ollama => 'Ollama (Local / Offline)',
        AiProviderType.localNpu => 'Local NPU / Foundry Local (Snapdragon X / On-Device)',
      };

  String get defaultModel => switch (this) {
        AiProviderType.gemini => 'gemini-2.5-flash',
        AiProviderType.openrouter => 'google/gemini-2.0-flash-exp:free',
        AiProviderType.openai => 'gpt-4o-mini',
        AiProviderType.ollama => 'llama3.2',
        AiProviderType.localNpu => 'phi-4-mini',
      };

  List<String> get recommendedModels => switch (this) {
        AiProviderType.gemini => const [
            'gemini-2.5-flash',
            'gemini-2.5-pro',
            'gemini-2.0-flash',
          ],
        AiProviderType.openrouter => const [
            'google/gemini-2.0-flash-exp:free',
            'meta-llama/llama-3.3-70b-instruct:free',
            'deepseek/deepseek-r1:free',
          ],
        AiProviderType.openai => const [
            'gpt-4o-mini',
            'gpt-4.1-mini',
            'gpt-4o',
          ],
        AiProviderType.ollama => const [
            'llama3.2',
            'qwen2.5:7b',
            'mistral',
            'gemma3',
          ],
        AiProviderType.localNpu => const [
            'phi-4-mini',
            'qwen2.5-7b-instruct',
            'llama-3.2-3b-instruct',
          ],
      };

  bool get requiresApiKey =>
      this != AiProviderType.ollama && this != AiProviderType.localNpu;

  bool get isLocalOffline =>
      this == AiProviderType.ollama || this == AiProviderType.localNpu;
}

class AiSettings {
  final AiProviderType provider;
  final String model;
  final String geminiApiKey;
  final String openaiApiKey;
  final String openrouterApiKey;
  final String ollamaBaseUrl;
  final String localNpuBaseUrl;
  final int totalRequests;
  final int estimatedTokensUsed;
  final DateTime? lastUsedAt;

  const AiSettings({
    this.provider = AiProviderType.gemini,
    this.model = 'gemini-2.5-flash',
    this.geminiApiKey = '',
    this.openaiApiKey = '',
    this.openrouterApiKey = '',
    this.ollamaBaseUrl = 'http://127.0.0.1:11434',
    this.localNpuBaseUrl = 'http://127.0.0.1:5272/v1',
    this.totalRequests = 0,
    this.estimatedTokensUsed = 0,
    this.lastUsedAt,
  });

  String get activeApiKey => switch (provider) {
        AiProviderType.gemini => geminiApiKey,
        AiProviderType.openai => openaiApiKey,
        AiProviderType.openrouter => openrouterApiKey,
        AiProviderType.ollama || AiProviderType.localNpu => '',
      };

  AiSettings copyWith({
    AiProviderType? provider,
    String? model,
    String? geminiApiKey,
    String? openaiApiKey,
    String? openrouterApiKey,
    String? ollamaBaseUrl,
    String? localNpuBaseUrl,
    int? totalRequests,
    int? estimatedTokensUsed,
    DateTime? lastUsedAt,
  }) =>
      AiSettings(
        provider: provider ?? this.provider,
        model: model ?? this.model,
        geminiApiKey: geminiApiKey ?? this.geminiApiKey,
        openaiApiKey: openaiApiKey ?? this.openaiApiKey,
        openrouterApiKey: openrouterApiKey ?? this.openrouterApiKey,
        ollamaBaseUrl: ollamaBaseUrl ?? this.ollamaBaseUrl,
        localNpuBaseUrl: localNpuBaseUrl ?? this.localNpuBaseUrl,
        totalRequests: totalRequests ?? this.totalRequests,
        estimatedTokensUsed: estimatedTokensUsed ?? this.estimatedTokensUsed,
        lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      );

  Map<String, dynamic> toJson() => {
        'provider': provider.name,
        'model': model,
        'geminiApiKey': geminiApiKey,
        'openaiApiKey': openaiApiKey,
        'openrouterApiKey': openrouterApiKey,
        'ollamaBaseUrl': ollamaBaseUrl,
        'localNpuBaseUrl': localNpuBaseUrl,
        'totalRequests': totalRequests,
        'estimatedTokensUsed': estimatedTokensUsed,
        'lastUsedAt': lastUsedAt?.toIso8601String(),
      };

  factory AiSettings.fromJson(Map<String, dynamic> json) => AiSettings(
        provider: AiProviderType.values.firstWhere(
          (p) => p.name == json['provider'],
          orElse: () => AiProviderType.gemini,
        ),
        model: json['model'] as String? ?? 'gemini-2.5-flash',
        geminiApiKey: json['geminiApiKey'] as String? ?? '',
        openaiApiKey: json['openaiApiKey'] as String? ?? '',
        openrouterApiKey: json['openrouterApiKey'] as String? ?? '',
        ollamaBaseUrl:
            json['ollamaBaseUrl'] as String? ?? 'http://127.0.0.1:11434',
        localNpuBaseUrl:
            json['localNpuBaseUrl'] as String? ?? 'http://127.0.0.1:5272/v1',
        totalRequests: json['totalRequests'] as int? ?? 0,
        estimatedTokensUsed: json['estimatedTokensUsed'] as int? ?? 0,
        lastUsedAt: json['lastUsedAt'] != null
            ? DateTime.tryParse(json['lastUsedAt'] as String)
            : null,
      );
}

/// Voice Mode: Online/System Voice (default) or Optional Offline Natural Voice (Kokoro TTS).
enum KoshiraVoiceMode { onlineSystem, offlineKokoro }

extension KoshiraVoiceModeX on KoshiraVoiceMode {
  String get label => switch (this) {
        KoshiraVoiceMode.onlineSystem => 'Online Voice',
        KoshiraVoiceMode.offlineKokoro => 'Offline Natural Voice',
      };

  String get subtitle => switch (this) {
        KoshiraVoiceMode.onlineSystem =>
            'Default — uses your OS\'s highest-quality natural/neural voice with zero extra downloads',
        KoshiraVoiceMode.offlineKokoro =>
            'Optional Kokoro TTS engine — download a single offline AI voice pack (af_heart or am_michael)',
      };
}

/// Supported single-install Offline Natural AI Voice Packs powered by Kokoro TTS.
/// Users install ONLY ONE selected voice (never both) to keep storage & app size small.
enum KokoroVoicePack { afHeart, amMichael }

extension KokoroVoicePackX on KokoroVoicePack {
  String get voiceId => switch (this) {
        KokoroVoicePack.afHeart => 'af_heart',
        KokoroVoicePack.amMichael => 'am_michael',
      };

  String get genderLabel => switch (this) {
        KokoroVoicePack.afHeart => 'Female',
        KokoroVoicePack.amMichael => 'Male',
      };

  String get displayName => switch (this) {
        KokoroVoicePack.afHeart => 'Female — af_heart',
        KokoroVoicePack.amMichael => 'Male — am_michael',
      };

  String get description => switch (this) {
        KokoroVoicePack.afHeart =>
            'Warm, natural neural female voice (Kokoro TTS · af_heart)',
        KokoroVoicePack.amMichael =>
            'Clear, natural neural male voice (Kokoro TTS · am_michael)',
      };

  String get voiceFileName => '$voiceId.bin';

  String get voiceDownloadUrl =>
      'https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX/resolve/main/voices/$voiceFileName';

  KoshiraVoiceChoice get fallbackVoiceChoice => switch (this) {
        KokoroVoicePack.afHeart => KoshiraVoiceChoice.bestFemale,
        KokoroVoicePack.amMichael => KoshiraVoiceChoice.bestMale,
      };
}

/// Simplified 2-voice system for Online/System mode: Best Female Voice or Best Male Voice.
enum KoshiraVoiceChoice { bestFemale, bestMale }

extension KoshiraVoiceChoiceX on KoshiraVoiceChoice {
  String get label => switch (this) {
        KoshiraVoiceChoice.bestFemale => 'Best Female Voice',
        KoshiraVoiceChoice.bestMale => 'Best Male Voice',
      };

  String get subtitle => switch (this) {
        KoshiraVoiceChoice.bestFemale =>
            'Automatically selects your OS\'s highest-quality natural female voice',
        KoshiraVoiceChoice.bestMale =>
            'Automatically selects your OS\'s highest-quality natural male voice',
      };
}

class KoshiraVoiceSettings {
  final KoshiraVoiceMode voiceMode;
  final KoshiraVoiceChoice voiceChoice;
  final KokoroVoicePack? installedKokoroVoice;
  final bool kokoroEngineInstalled;
  final double speechRate; // 0.35..0.65 (flutter_tts scale)
  final bool speakMorningBriefing;
  final bool speakReminders;
  final bool speakAssistantReplies;
  final bool speakResearchAnnouncements;
  final bool speakDetoxMessages;
  final bool speakFocusNotifications;
  final bool wakeWordEnabled; // Strictly optional (off by default)
  final String assistantName; // Default: "Koshira"
  final String wakePhrase; // Default: "Hey Koshira"

  const KoshiraVoiceSettings({
    this.voiceMode = KoshiraVoiceMode.onlineSystem,
    this.voiceChoice = KoshiraVoiceChoice.bestFemale,
    this.installedKokoroVoice,
    this.kokoroEngineInstalled = false,
    this.speechRate = 0.48,
    this.speakMorningBriefing = false,
    this.speakReminders = false,
    this.speakAssistantReplies = false,
    this.speakResearchAnnouncements = true,
    this.speakDetoxMessages = true,
    this.speakFocusNotifications = true,
    this.wakeWordEnabled = false,
    this.assistantName = 'Koshira',
    this.wakePhrase = 'Hey Koshira',
  });

  /// Returns a concise human-readable summary of the active voice.
  String get activeVoiceSummary {
    if (voiceMode == KoshiraVoiceMode.offlineKokoro &&
        kokoroEngineInstalled &&
        installedKokoroVoice != null) {
      return 'Kokoro Offline · ${installedKokoroVoice!.displayName}';
    }
    return 'Online Voice · ${voiceChoice.label}';
  }

  /// Effective system fallback choice matching the user's selected gender.
  KoshiraVoiceChoice get effectiveSystemFallbackChoice {
    if (voiceMode == KoshiraVoiceMode.offlineKokoro &&
        installedKokoroVoice != null) {
      return installedKokoroVoice!.fallbackVoiceChoice;
    }
    return voiceChoice;
  }

  KoshiraVoiceSettings copyWith({
    KoshiraVoiceMode? voiceMode,
    KoshiraVoiceChoice? voiceChoice,
    KokoroVoicePack? installedKokoroVoice,
    bool clearInstalledKokoroVoice = false,
    bool? kokoroEngineInstalled,
    double? speechRate,
    bool? speakMorningBriefing,
    bool? speakReminders,
    bool? speakAssistantReplies,
    bool? speakResearchAnnouncements,
    bool? speakDetoxMessages,
    bool? speakFocusNotifications,
    bool? wakeWordEnabled,
    String? assistantName,
    String? wakePhrase,
  }) =>
      KoshiraVoiceSettings(
        voiceMode: voiceMode ?? this.voiceMode,
        voiceChoice: voiceChoice ?? this.voiceChoice,
        installedKokoroVoice: clearInstalledKokoroVoice
            ? null
            : (installedKokoroVoice ?? this.installedKokoroVoice),
        kokoroEngineInstalled:
            kokoroEngineInstalled ?? this.kokoroEngineInstalled,
        speechRate: speechRate ?? this.speechRate,
        speakMorningBriefing:
            speakMorningBriefing ?? this.speakMorningBriefing,
        speakReminders: speakReminders ?? this.speakReminders,
        speakAssistantReplies:
            speakAssistantReplies ?? this.speakAssistantReplies,
        speakResearchAnnouncements:
            speakResearchAnnouncements ?? this.speakResearchAnnouncements,
        speakDetoxMessages: speakDetoxMessages ?? this.speakDetoxMessages,
        speakFocusNotifications:
            speakFocusNotifications ?? this.speakFocusNotifications,
        wakeWordEnabled: wakeWordEnabled ?? this.wakeWordEnabled,
        assistantName: assistantName ?? this.assistantName,
        wakePhrase: wakePhrase ?? this.wakePhrase,
      );

  Map<String, dynamic> toJson() => {
        'voiceMode': voiceMode.name,
        'voiceChoice': voiceChoice.name,
        'installedKokoroVoice': installedKokoroVoice?.name,
        'kokoroEngineInstalled': kokoroEngineInstalled,
        'speechRate': speechRate,
        'speakMorningBriefing': speakMorningBriefing,
        'speakReminders': speakReminders,
        'speakAssistantReplies': speakAssistantReplies,
        'speakResearchAnnouncements': speakResearchAnnouncements,
        'speakDetoxMessages': speakDetoxMessages,
        'speakFocusNotifications': speakFocusNotifications,
        'wakeWordEnabled': wakeWordEnabled,
        'assistantName': assistantName,
        'wakePhrase': wakePhrase,
      };

  factory KoshiraVoiceSettings.fromJson(Map<String, dynamic> json) =>
      KoshiraVoiceSettings(
        voiceMode: KoshiraVoiceMode.values.firstWhere(
          (m) => m.name == json['voiceMode'],
          orElse: () => KoshiraVoiceMode.onlineSystem,
        ),
        voiceChoice: KoshiraVoiceChoice.values.firstWhere(
          (v) => v.name == json['voiceChoice'],
          orElse: () => KoshiraVoiceChoice.bestFemale,
        ),
        installedKokoroVoice: json['installedKokoroVoice'] != null
            ? KokoroVoicePack.values.cast<KokoroVoicePack?>().firstWhere(
                  (p) => p?.name == json['installedKokoroVoice'],
                  orElse: () => null,
                )
            : null,
        kokoroEngineInstalled: json['kokoroEngineInstalled'] as bool? ?? false,
        speechRate: (json['speechRate'] as num?)?.toDouble() ?? 0.48,
        speakMorningBriefing: json['speakMorningBriefing'] as bool? ?? false,
        speakReminders: json['speakReminders'] as bool? ?? false,
        speakAssistantReplies: json['speakAssistantReplies'] as bool? ?? false,
        speakResearchAnnouncements:
            json['speakResearchAnnouncements'] as bool? ?? true,
        speakDetoxMessages: json['speakDetoxMessages'] as bool? ?? true,
        speakFocusNotifications:
            json['speakFocusNotifications'] as bool? ?? true,
        wakeWordEnabled: json['wakeWordEnabled'] as bool? ?? false,
        assistantName: json['assistantName'] as String? ?? 'Koshira',
        wakePhrase: json['wakePhrase'] as String? ?? 'Hey Koshira',
      );
}

class ResearchMilestone {
  final String id;
  final String title;
  final bool isCompleted;

  const ResearchMilestone({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  ResearchMilestone copyWith({String? id, String? title, bool? isCompleted}) =>
      ResearchMilestone(
        id: id ?? this.id,
        title: title ?? this.title,
        isCompleted: isCompleted ?? this.isCompleted,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
      };

  factory ResearchMilestone.fromJson(Map<String, dynamic> json) =>
      ResearchMilestone(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Milestone',
        isCompleted: json['isCompleted'] as bool? ?? false,
      );
}

class ResearchSessionRecord {
  final String id;
  final String projectName;
  final String goal;
  final int durationMinutes;
  final int milestonesCompleted;
  final DateTime completedAt;

  const ResearchSessionRecord({
    required this.id,
    required this.projectName,
    required this.goal,
    required this.durationMinutes,
    this.milestonesCompleted = 0,
    required this.completedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'projectName': projectName,
        'goal': goal,
        'durationMinutes': durationMinutes,
        'milestonesCompleted': milestonesCompleted,
        'completedAt': completedAt.toIso8601String(),
      };

  factory ResearchSessionRecord.fromJson(Map<String, dynamic> json) =>
      ResearchSessionRecord(
        id: json['id'] as String,
        projectName: json['projectName'] as String? ?? 'Research Project',
        goal: json['goal'] as String? ?? 'Deep Research',
        durationMinutes: json['durationMinutes'] as int? ?? 50,
        milestonesCompleted: json['milestonesCompleted'] as int? ?? 0,
        completedAt: DateTime.parse(json['completedAt'] as String),
      );
}

class ResearchModeState {
  final String currentProject;
  final String currentGoal;
  final int focusMinutesToday;
  final int focusMinutesThisWeek;
  final int researchStreakDays;
  final String? lastSessionTaskId;
  final String? lastSessionTaskTitle;
  final DateTime? lastSessionAt;
  final List<ResearchMilestone> milestones;
  final List<ResearchSessionRecord> history;

  const ResearchModeState({
    this.currentProject = 'Not set',
    this.currentGoal = 'Complete next research milestone',
    this.focusMinutesToday = 0,
    this.focusMinutesThisWeek = 0,
    this.researchStreakDays = 0,
    this.lastSessionTaskId,
    this.lastSessionTaskTitle,
    this.lastSessionAt,
    this.milestones = const [],
    this.history = const [],
  });

  ResearchModeState copyWith({
    String? currentProject,
    String? currentGoal,
    int? focusMinutesToday,
    int? focusMinutesThisWeek,
    int? researchStreakDays,
    String? lastSessionTaskId,
    String? lastSessionTaskTitle,
    DateTime? lastSessionAt,
    List<ResearchMilestone>? milestones,
    List<ResearchSessionRecord>? history,
  }) =>
      ResearchModeState(
        currentProject: currentProject ?? this.currentProject,
        currentGoal: currentGoal ?? this.currentGoal,
        focusMinutesToday: focusMinutesToday ?? this.focusMinutesToday,
        focusMinutesThisWeek: focusMinutesThisWeek ?? this.focusMinutesThisWeek,
        researchStreakDays: researchStreakDays ?? this.researchStreakDays,
        lastSessionTaskId: lastSessionTaskId ?? this.lastSessionTaskId,
        lastSessionTaskTitle: lastSessionTaskTitle ?? this.lastSessionTaskTitle,
        lastSessionAt: lastSessionAt ?? this.lastSessionAt,
        milestones: milestones ?? this.milestones,
        history: history ?? this.history,
      );

  Map<String, dynamic> toJson() => {
        'currentProject': currentProject,
        'currentGoal': currentGoal,
        'focusMinutesToday': focusMinutesToday,
        'focusMinutesThisWeek': focusMinutesThisWeek,
        'researchStreakDays': researchStreakDays,
        'lastSessionTaskId': lastSessionTaskId,
        'lastSessionTaskTitle': lastSessionTaskTitle,
        'lastSessionAt': lastSessionAt?.toIso8601String(),
        'milestones': milestones.map((m) => m.toJson()).toList(),
        'history': history.map((h) => h.toJson()).toList(),
      };

  factory ResearchModeState.fromJson(Map<String, dynamic> json) =>
      ResearchModeState(
        currentProject: json['currentProject'] as String? ?? 'Not set',
        currentGoal: json['currentGoal'] as String? ??
            'Complete next research milestone',
        focusMinutesToday: json['focusMinutesToday'] as int? ?? 0,
        focusMinutesThisWeek: json['focusMinutesThisWeek'] as int? ?? 0,
        researchStreakDays: json['researchStreakDays'] as int? ?? 0,
        lastSessionTaskId: json['lastSessionTaskId'] as String?,
        lastSessionTaskTitle: json['lastSessionTaskTitle'] as String?,
        lastSessionAt: json['lastSessionAt'] != null
            ? DateTime.tryParse(json['lastSessionAt'] as String)
            : null,
        milestones: (json['milestones'] as List<dynamic>? ?? const [])
            .map((e) => ResearchMilestone.fromJson(e as Map<String, dynamic>))
            .toList(),
        history: (json['history'] as List<dynamic>? ?? const [])
            .map((e) =>
                ResearchSessionRecord.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

enum DetoxBlockMode { softBlock, hardBlock }

extension DetoxBlockModeX on DetoxBlockMode {
  String get label => switch (this) {
        DetoxBlockMode.softBlock => 'Soft Block Mode',
        DetoxBlockMode.hardBlock => 'Hard Block Mode',
      };

  String get subtitle => switch (this) {
        DetoxBlockMode.softBlock =>
            '10-second mindful countdown with motivational coaching before continuing',
        DetoxBlockMode.hardBlock =>
            'Full-screen supportive lock until your Detox session finishes',
      };
}

enum DetoxStatus { inactive, active, paused }

extension DetoxStatusX on DetoxStatus {
  String get label => switch (this) {
        DetoxStatus.inactive => 'Inactive',
        DetoxStatus.active => 'Active',
        DetoxStatus.paused => 'Paused',
      };
}

class DetoxSessionRecord {
  final String id;
  final String focusGoal;
  final int durationMinutes;
  final int blockedAppsCount;
  final int blockedWebsitesCount;
  final DateTime completedAt;

  const DetoxSessionRecord({
    required this.id,
    required this.focusGoal,
    required this.durationMinutes,
    required this.blockedAppsCount,
    required this.blockedWebsitesCount,
    required this.completedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'focusGoal': focusGoal,
        'durationMinutes': durationMinutes,
        'blockedAppsCount': blockedAppsCount,
        'blockedWebsitesCount': blockedWebsitesCount,
        'completedAt': completedAt.toIso8601String(),
      };

  factory DetoxSessionRecord.fromJson(Map<String, dynamic> json) =>
      DetoxSessionRecord(
        id: json['id'] as String,
        focusGoal: json['focusGoal'] as String? ?? 'Deep Focus',
        durationMinutes: json['durationMinutes'] as int? ?? 45,
        blockedAppsCount: json['blockedAppsCount'] as int? ?? 0,
        blockedWebsitesCount: json['blockedWebsitesCount'] as int? ?? 0,
        completedAt: DateTime.parse(json['completedAt'] as String),
      );
}

class DetoxModeState {
  final DetoxStatus status;
  final DetoxBlockMode blockMode;
  final int configuredMinutes;
  final int remainingSeconds;
  final List<String> blockedApps;
  final List<String> blockedWebsites;
  final String currentFocusGoal;
  final int totalCompletedSessions;
  final int totalDetoxMinutes;
  final int blocksTriggeredCount;
  final List<DetoxSessionRecord> history;

  const DetoxModeState({
    this.status = DetoxStatus.inactive,
    this.blockMode = DetoxBlockMode.softBlock,
    this.configuredMinutes = 45,
    this.remainingSeconds = 45 * 60,
    this.blockedApps = const [],
    this.blockedWebsites = const [],
    this.currentFocusGoal = 'Distraction-free focus',
    this.totalCompletedSessions = 0,
    this.totalDetoxMinutes = 0,
    this.blocksTriggeredCount = 0,
    this.history = const [],
  });

  String get formattedRemaining {
    final m = (remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (remainingSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  DetoxModeState copyWith({
    DetoxStatus? status,
    DetoxBlockMode? blockMode,
    int? configuredMinutes,
    int? remainingSeconds,
    List<String>? blockedApps,
    List<String>? blockedWebsites,
    String? currentFocusGoal,
    int? totalCompletedSessions,
    int? totalDetoxMinutes,
    int? blocksTriggeredCount,
    List<DetoxSessionRecord>? history,
  }) =>
      DetoxModeState(
        status: status ?? this.status,
        blockMode: blockMode ?? this.blockMode,
        configuredMinutes: configuredMinutes ?? this.configuredMinutes,
        remainingSeconds: remainingSeconds ?? this.remainingSeconds,
        blockedApps: blockedApps ?? this.blockedApps,
        blockedWebsites: blockedWebsites ?? this.blockedWebsites,
        currentFocusGoal: currentFocusGoal ?? this.currentFocusGoal,
        totalCompletedSessions:
            totalCompletedSessions ?? this.totalCompletedSessions,
        totalDetoxMinutes: totalDetoxMinutes ?? this.totalDetoxMinutes,
        blocksTriggeredCount:
            blocksTriggeredCount ?? this.blocksTriggeredCount,
        history: history ?? this.history,
      );

  Map<String, dynamic> toJson() => {
        'status': status.name,
        'blockMode': blockMode.name,
        'configuredMinutes': configuredMinutes,
        'remainingSeconds': remainingSeconds,
        'blockedApps': blockedApps,
        'blockedWebsites': blockedWebsites,
        'currentFocusGoal': currentFocusGoal,
        'totalCompletedSessions': totalCompletedSessions,
        'totalDetoxMinutes': totalDetoxMinutes,
        'blocksTriggeredCount': blocksTriggeredCount,
        'history': history.map((h) => h.toJson()).toList(),
      };

  factory DetoxModeState.fromJson(Map<String, dynamic> json) => DetoxModeState(
        status: DetoxStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => DetoxStatus.inactive,
        ),
        blockMode: DetoxBlockMode.values.firstWhere(
          (m) => m.name == json['blockMode'],
          orElse: () => DetoxBlockMode.softBlock,
        ),
        configuredMinutes: json['configuredMinutes'] as int? ?? 45,
        remainingSeconds: json['remainingSeconds'] as int? ??
            ((json['configuredMinutes'] as int? ?? 45) * 60),
        blockedApps:
            (json['blockedApps'] as List<dynamic>? ?? const []).cast<String>(),
        blockedWebsites: (json['blockedWebsites'] as List<dynamic>? ?? const [])
            .cast<String>(),
        currentFocusGoal:
            json['currentFocusGoal'] as String? ?? 'Distraction-free focus',
        totalCompletedSessions: json['totalCompletedSessions'] as int? ?? 0,
        totalDetoxMinutes: json['totalDetoxMinutes'] as int? ?? 0,
        blocksTriggeredCount: json['blocksTriggeredCount'] as int? ?? 0,
        history: (json['history'] as List<dynamic>? ?? const [])
            .map((e) => DetoxSessionRecord.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class OnboardingProgress {
  final int currentStep; // 0..7
  final bool completed;
  final List<String> selectedServices; // google_calendar, outlook_calendar, google_tasks, ms_todo
  final bool notificationsEnabled;

  const OnboardingProgress({
    this.currentStep = 0,
    this.completed = false,
    this.selectedServices = const ['google_calendar', 'google_tasks'],
    this.notificationsEnabled = true,
  });

  OnboardingProgress copyWith({
    int? currentStep,
    bool? completed,
    List<String>? selectedServices,
    bool? notificationsEnabled,
  }) =>
      OnboardingProgress(
        currentStep: currentStep ?? this.currentStep,
        completed: completed ?? this.completed,
        selectedServices: selectedServices ?? this.selectedServices,
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      );

  Map<String, dynamic> toJson() => {
        'currentStep': currentStep,
        'completed': completed,
        'selectedServices': selectedServices,
        'notificationsEnabled': notificationsEnabled,
      };

  factory OnboardingProgress.fromJson(Map<String, dynamic> json) =>
      OnboardingProgress(
        currentStep: json['currentStep'] as int? ?? 0,
        completed: json['completed'] as bool? ?? false,
        selectedServices:
            (json['selectedServices'] as List<dynamic>? ?? ['google_calendar', 'google_tasks'])
                .cast<String>(),
        notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      );
}

class CalendarColorPrefs {
  final int googleColor;
  final int outlookColor;
  final int localColor;

  const CalendarColorPrefs({
    this.googleColor = 0xFF10B981,
    this.outlookColor = 0xFF3B82F6,
    this.localColor = 0xFF9333EA,
  });

  CalendarColorPrefs copyWith({
    int? googleColor,
    int? outlookColor,
    int? localColor,
  }) =>
      CalendarColorPrefs(
        googleColor: googleColor ?? this.googleColor,
        outlookColor: outlookColor ?? this.outlookColor,
        localColor: localColor ?? this.localColor,
      );

  Map<String, dynamic> toJson() => {
        'googleColor': googleColor,
        'outlookColor': outlookColor,
        'localColor': localColor,
      };

  factory CalendarColorPrefs.fromJson(Map<String, dynamic> json) =>
      CalendarColorPrefs(
        googleColor: json['googleColor'] as int? ?? 0xFF10B981,
        outlookColor: json['outlookColor'] as int? ?? 0xFF3B82F6,
        localColor: json['localColor'] as int? ?? 0xFF9333EA,
      );
}

enum FocusModeType { pomodoro, deepWork }

extension FocusModeTypeX on FocusModeType {
  String get label => switch (this) {
        FocusModeType.pomodoro => 'Pomodoro Mode',
        FocusModeType.deepWork => 'Deep Work Block',
      };

  String get subtitle => switch (this) {
        FocusModeType.pomodoro => '25m focus sprints · 5m short & 15m long breaks',
        FocusModeType.deepWork => '50m or 90m uninterrupted blocks · 10m recovery break',
      };
}

class FocusSettings {
  final FocusModeType mode;
  final int deepWorkMinutes; // 50 or 90
  final bool suppressNotifications;
  final bool enableBreakReminders;

  const FocusSettings({
    this.mode = FocusModeType.pomodoro,
    this.deepWorkMinutes = 50,
    this.suppressNotifications = true,
    this.enableBreakReminders = true,
  });

  int get focusMinutes =>
      mode == FocusModeType.deepWork ? deepWorkMinutes : 25;

  int get shortBreakMinutes => mode == FocusModeType.deepWork ? 10 : 5;

  int get longBreakMinutes => 15;

  FocusSettings copyWith({
    FocusModeType? mode,
    int? deepWorkMinutes,
    bool? suppressNotifications,
    bool? enableBreakReminders,
  }) =>
      FocusSettings(
        mode: mode ?? this.mode,
        deepWorkMinutes: deepWorkMinutes ?? this.deepWorkMinutes,
        suppressNotifications:
            suppressNotifications ?? this.suppressNotifications,
        enableBreakReminders: enableBreakReminders ?? this.enableBreakReminders,
      );

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'deepWorkMinutes': deepWorkMinutes,
        'suppressNotifications': suppressNotifications,
        'enableBreakReminders': enableBreakReminders,
      };

  factory FocusSettings.fromJson(Map<String, dynamic> json) => FocusSettings(
        mode: FocusModeType.values.firstWhere(
          (m) => m.name == json['mode'],
          orElse: () => FocusModeType.pomodoro,
        ),
        deepWorkMinutes: json['deepWorkMinutes'] as int? ?? 50,
        suppressNotifications: json['suppressNotifications'] as bool? ?? true,
        enableBreakReminders: json['enableBreakReminders'] as bool? ?? true,
      );
}

class FocusSessionRecord {
  final String id;
  final FocusModeType mode;
  final int durationMinutes;
  final String? taskId;
  final String? taskTitle;
  final int tasksCompletedCount;
  final DateTime completedAt;

  const FocusSessionRecord({
    required this.id,
    required this.mode,
    required this.durationMinutes,
    this.taskId,
    this.taskTitle,
    this.tasksCompletedCount = 0,
    required this.completedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'mode': mode.name,
        'durationMinutes': durationMinutes,
        'taskId': taskId,
        'taskTitle': taskTitle,
        'tasksCompletedCount': tasksCompletedCount,
        'completedAt': completedAt.toIso8601String(),
      };

  factory FocusSessionRecord.fromJson(Map<String, dynamic> json) =>
      FocusSessionRecord(
        id: json['id'] as String,
        mode: FocusModeType.values.firstWhere(
          (m) => m.name == json['mode'],
          orElse: () => FocusModeType.pomodoro,
        ),
        durationMinutes: json['durationMinutes'] as int? ?? 25,
        taskId: json['taskId'] as String?,
        taskTitle: json['taskTitle'] as String?,
        tasksCompletedCount: json['tasksCompletedCount'] as int? ?? 0,
        completedAt: DateTime.parse(json['completedAt'] as String),
      );
}
