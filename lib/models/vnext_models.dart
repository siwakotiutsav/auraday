enum ReminderType { task, meeting, habit, morningBriefing }

extension ReminderTypeX on ReminderType {
  String get label => switch (this) {
        ReminderType.task => 'Upcoming Task',
        ReminderType.meeting => 'Meeting',
        ReminderType.habit => 'Habit',
        ReminderType.morningBriefing => 'Morning Briefing',
      };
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

enum AiProviderType { gemini, openai, openrouter, ollama }

extension AiProviderTypeX on AiProviderType {
  String get label => switch (this) {
        AiProviderType.gemini => 'Google Gemini (Free Tier Default)',
        AiProviderType.openai => 'OpenAI',
        AiProviderType.openrouter => 'OpenRouter (Free & Paid Models)',
        AiProviderType.ollama => 'Ollama (Local / Offline)',
      };

  String get defaultModel => switch (this) {
        AiProviderType.gemini => 'gemini-2.5-flash',
        AiProviderType.openai => 'gpt-4o-mini',
        AiProviderType.openrouter => 'google/gemini-2.0-flash-exp:free',
        AiProviderType.ollama => 'llama3.2',
      };

  List<String> get recommendedModels => switch (this) {
        AiProviderType.gemini => const [
            'gemini-2.5-flash',
            'gemini-2.5-pro',
            'gemini-2.0-flash',
          ],
        AiProviderType.openai => const [
            'gpt-4o-mini',
            'gpt-4.1-mini',
            'gpt-4o',
          ],
        AiProviderType.openrouter => const [
            'google/gemini-2.0-flash-exp:free',
            'meta-llama/llama-3.3-70b-instruct:free',
            'deepseek/deepseek-r1:free',
          ],
        AiProviderType.ollama => const [
            'llama3.2',
            'qwen2.5:7b',
            'mistral',
            'gemma3',
          ],
      };

  bool get requiresApiKey => this != AiProviderType.ollama;
}

class AiSettings {
  final AiProviderType provider;
  final String model;
  final String geminiApiKey;
  final String openaiApiKey;
  final String openrouterApiKey;
  final String ollamaBaseUrl;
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
    this.totalRequests = 0,
    this.estimatedTokensUsed = 0,
    this.lastUsedAt,
  });

  String get activeApiKey => switch (provider) {
        AiProviderType.gemini => geminiApiKey,
        AiProviderType.openai => openaiApiKey,
        AiProviderType.openrouter => openrouterApiKey,
        AiProviderType.ollama => '',
      };

  AiSettings copyWith({
    AiProviderType? provider,
    String? model,
    String? geminiApiKey,
    String? openaiApiKey,
    String? openrouterApiKey,
    String? ollamaBaseUrl,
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
        ollamaBaseUrl: json['ollamaBaseUrl'] as String? ?? 'http://127.0.0.1:11434',
        totalRequests: json['totalRequests'] as int? ?? 0,
        estimatedTokensUsed: json['estimatedTokensUsed'] as int? ?? 0,
        lastUsedAt: json['lastUsedAt'] != null
            ? DateTime.tryParse(json['lastUsedAt'] as String)
            : null,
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
