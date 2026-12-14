enum VoiceEnginePreference { kokoro, piper, systemNeural }

extension VoiceEnginePreferenceX on VoiceEnginePreference {
  String get label => switch (this) {
        VoiceEnginePreference.kokoro => 'Kokoro TTS (Primary · Neural Offline)',
        VoiceEnginePreference.piper => 'Piper TTS (Secondary · Fast Offline)',
        VoiceEnginePreference.systemNeural => 'Device Neural Voice (Built-In)',
      };

  String get subtitle => switch (this) {
        VoiceEnginePreference.kokoro =>
          'Ultra-natural 82M neural TTS via local Kokoro endpoint (auto-falls back to Piper / OS voice).',
        VoiceEnginePreference.piper =>
          'Lightweight offline ONNX neural TTS via local Piper CLI or server (auto-falls back to OS voice).',
        VoiceEnginePreference.systemNeural =>
          'Uses your device\'s best installed neural voice immediately with zero extra setup.',
      };
}

enum ExecutionPrivacyMode { localOnly, hybrid, cloudEnhanced }

extension ExecutionPrivacyModeX on ExecutionPrivacyMode {
  String get label => switch (this) {
        ExecutionPrivacyMode.localOnly => 'Local Only',
        ExecutionPrivacyMode.hybrid => 'Hybrid (Recommended)',
        ExecutionPrivacyMode.cloudEnhanced => 'Cloud Enhanced',
      };

  String get description => switch (this) {
        ExecutionPrivacyMode.localOnly =>
          'Prefers local TTS (Kokoro / Piper / OS), local speech recognition, and local Ollama / offline smart planner. Blocks outbound cloud AI requests.',
        ExecutionPrivacyMode.hybrid =>
          'Runs voice synthesis & caching locally on your device, while using Cloud AI (Gemini / OpenAI / OpenRouter) when helpful for richer planning.',
        ExecutionPrivacyMode.cloudEnhanced =>
          'Enables full cloud AI reasoning with highest-quality responses and optional cloud-hosted voice endpoints where available.',
      };
}

enum VoiceGender { female, male }

class AuraVoiceProfile {
  final String id;
  final String name;
  final String tagline;
  final String description;
  final VoiceGender gender;
  final String kokoroVoiceId;
  final String piperModelName;
  final double defaultPitch;
  final double defaultRateOffset;
  final List<String> osVoiceHints;
  final String previewSample;

  const AuraVoiceProfile({
    required this.id,
    required this.name,
    required this.tagline,
    required this.description,
    required this.gender,
    required this.kokoroVoiceId,
    required this.piperModelName,
    required this.defaultPitch,
    this.defaultRateOffset = 0.0,
    required this.osVoiceHints,
    required this.previewSample,
  });

  static const AuraVoiceProfile sita = AuraVoiceProfile(
    id: 'sita',
    name: 'Sita',
    tagline: 'Female Warm · Default',
    description:
        'Warm, expressive, and reassuring voice designed for calm morning briefings and friendly daily check-ins.',
    gender: VoiceGender.female,
    kokoroVoiceId: 'af_heart',
    piperModelName: 'en_US-amy-medium',
    defaultPitch: 1.05,
    defaultRateOffset: -0.02,
    osVoiceHints: ['aria', 'jenny', 'samantha', 'ava', 'zira', 'female'],
    previewSample:
        'Good morning! I am Sita, your warm AuraDay assistant. Today looks clear and focused—let us make it a wonderful day.',
  );

  static const AuraVoiceProfile rabina = AuraVoiceProfile(
    id: 'rabina',
    name: 'Rabina',
    tagline: 'Female Professional',
    description:
        'Crisp, clear, and poised executive tone ideal for calendar summaries, project planning, and priority briefings.',
    gender: VoiceGender.female,
    kokoroVoiceId: 'af_bella',
    piperModelName: 'en_US-lessac-medium',
    defaultPitch: 0.98,
    defaultRateOffset: 0.03,
    osVoiceHints: ['sonia', 'sara', 'victoria', 'allison', 'karen', 'female'],
    previewSample:
        'Hello, I am Rabina. Your schedule is organized, your top priorities are ready, and I will keep your day running on time.',
  );

  static const AuraVoiceProfile utsav = AuraVoiceProfile(
    id: 'utsav',
    name: 'Utsav',
    tagline: 'Male Professional',
    description:
        'Composed, steady, and articulate voice tailored for deep-focus planning, study schedules, and structured updates.',
    gender: VoiceGender.male,
    kokoroVoiceId: 'am_michael',
    piperModelName: 'en_US-ryan-medium',
    defaultPitch: 0.88,
    defaultRateOffset: 0.0,
    osVoiceHints: ['guy', 'davis', 'daniel', 'alex', 'david', 'male'],
    previewSample:
        'Hi, I am Utsav. I have reviewed your Outlook and Google calendars and lined up your key focus blocks for today.',
  );

  static const AuraVoiceProfile ram = AuraVoiceProfile(
    id: 'ram',
    name: 'Ram',
    tagline: 'Male Friendly',
    description:
        'Upbeat, approachable, and energetic voice great for habit streaks, reminders, and motivating daily check-ins.',
    gender: VoiceGender.male,
    kokoroVoiceId: 'am_adam',
    piperModelName: 'en_US-joe-medium',
    defaultPitch: 0.94,
    defaultRateOffset: 0.04,
    osVoiceHints: ['andrew', 'christopher', 'tom', 'mark', 'male'],
    previewSample:
        'Hey there! I am Ram, your friendly AuraDay assistant. Your habit streak is going strong—ready to knock out today\'s goals?',
  );

  static const List<AuraVoiceProfile> builtInProfiles = [
    sita,
    rabina,
    utsav,
    ram,
  ];

  static AuraVoiceProfile byId(String id) {
    for (final p in builtInProfiles) {
      if (p.id == id) return p;
    }
    return sita;
  }
}

class VoiceSystemSettings {
  final String selectedProfileId;
  final VoiceEnginePreference preferredEngine;
  final double speed; // 0.5 .. 1.75 (1.0 = natural normal)
  final double volume; // 0.0 .. 1.0
  final bool enableCaching;
  final bool aiVoiceEnabled;
  final bool aiMuted;
  final bool readRemindersAloud;
  final String kokoroEndpoint;
  final String piperExecutablePath;
  final String piperModelsDir;
  final ExecutionPrivacyMode privacyMode;

  const VoiceSystemSettings({
    this.selectedProfileId = 'sita',
    this.preferredEngine = VoiceEnginePreference.kokoro,
    this.speed = 1.0,
    this.volume = 0.95,
    this.enableCaching = true,
    this.aiVoiceEnabled = true,
    this.aiMuted = false,
    this.readRemindersAloud = true,
    this.kokoroEndpoint = 'http://127.0.0.1:8880',
    this.piperExecutablePath = 'piper',
    this.piperModelsDir = '',
    this.privacyMode = ExecutionPrivacyMode.hybrid,
  });

  AuraVoiceProfile get activeProfile =>
      AuraVoiceProfile.byId(selectedProfileId);

  VoiceSystemSettings copyWith({
    String? selectedProfileId,
    VoiceEnginePreference? preferredEngine,
    double? speed,
    double? volume,
    bool? enableCaching,
    bool? aiVoiceEnabled,
    bool? aiMuted,
    bool? readRemindersAloud,
    String? kokoroEndpoint,
    String? piperExecutablePath,
    String? piperModelsDir,
    ExecutionPrivacyMode? privacyMode,
  }) =>
      VoiceSystemSettings(
        selectedProfileId: selectedProfileId ?? this.selectedProfileId,
        preferredEngine: preferredEngine ?? this.preferredEngine,
        speed: speed ?? this.speed,
        volume: volume ?? this.volume,
        enableCaching: enableCaching ?? this.enableCaching,
        aiVoiceEnabled: aiVoiceEnabled ?? this.aiVoiceEnabled,
        aiMuted: aiMuted ?? this.aiMuted,
        readRemindersAloud: readRemindersAloud ?? this.readRemindersAloud,
        kokoroEndpoint: kokoroEndpoint ?? this.kokoroEndpoint,
        piperExecutablePath: piperExecutablePath ?? this.piperExecutablePath,
        piperModelsDir: piperModelsDir ?? this.piperModelsDir,
        privacyMode: privacyMode ?? this.privacyMode,
      );

  Map<String, dynamic> toJson() => {
        'selectedProfileId': selectedProfileId,
        'preferredEngine': preferredEngine.name,
        'speed': speed,
        'volume': volume,
        'enableCaching': enableCaching,
        'aiVoiceEnabled': aiVoiceEnabled,
        'aiMuted': aiMuted,
        'readRemindersAloud': readRemindersAloud,
        'kokoroEndpoint': kokoroEndpoint,
        'piperExecutablePath': piperExecutablePath,
        'piperModelsDir': piperModelsDir,
        'privacyMode': privacyMode.name,
      };

  factory VoiceSystemSettings.fromJson(Map<String, dynamic> json) =>
      VoiceSystemSettings(
        selectedProfileId: json['selectedProfileId'] as String? ?? 'sita',
        preferredEngine: VoiceEnginePreference.values.firstWhere(
          (e) => e.name == json['preferredEngine'],
          orElse: () => VoiceEnginePreference.kokoro,
        ),
        speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
        volume: (json['volume'] as num?)?.toDouble() ?? 0.95,
        enableCaching: json['enableCaching'] as bool? ?? true,
        aiVoiceEnabled: json['aiVoiceEnabled'] as bool? ?? true,
        aiMuted: json['aiMuted'] as bool? ?? false,
        readRemindersAloud: json['readRemindersAloud'] as bool? ?? true,
        kokoroEndpoint:
            json['kokoroEndpoint'] as String? ?? 'http://127.0.0.1:8880',
        piperExecutablePath: json['piperExecutablePath'] as String? ?? 'piper',
        piperModelsDir: json['piperModelsDir'] as String? ?? '',
        privacyMode: ExecutionPrivacyMode.values.firstWhere(
          (m) => m.name == json['privacyMode'],
          orElse: () => ExecutionPrivacyMode.hybrid,
        ),
      );
}
