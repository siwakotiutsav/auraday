enum VoiceEnginePreference { systemNative, kokoroFallback, piperFallback }

extension VoiceEnginePreferenceX on VoiceEnginePreference {
  String get label => switch (this) {
        VoiceEnginePreference.systemNative =>
          'Native OS Voice (Default · Zero Download)',
        VoiceEnginePreference.kokoroFallback =>
          'Kokoro TTS (Optional Offline Fallback)',
        VoiceEnginePreference.piperFallback =>
          'Piper TTS (Optional Offline Fallback)',
      };

  String get subtitle => switch (this) {
        VoiceEnginePreference.systemNative =>
          'Uses your OS\'s highest-quality native voice (Google/Gemini on Android, Siri on iOS/macOS, Neural Voices on Windows, System TTS on Linux). Falls back to Kokoro/Piper only if unavailable.',
        VoiceEnginePreference.kokoroFallback =>
          'Optional local Kokoro neural endpoint. Only needed if your device has no suitable system voice.',
        VoiceEnginePreference.piperFallback =>
          'Optional local Piper ONNX engine. Only needed if your device has no suitable system voice.',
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
          'Uses native on-device TTS, local speech recognition, and local Ollama / offline smart planner. Blocks outbound cloud AI requests.',
        ExecutionPrivacyMode.hybrid =>
          'Uses your device\'s native voice locally, while using Cloud AI (Gemini / OpenAI / OpenRouter) when helpful for richer planning.',
        ExecutionPrivacyMode.cloudEnhanced =>
          'Enables full cloud AI reasoning with highest-quality responses alongside your device\'s best native voice.',
      };
}

enum VoiceGender { female, male }

class DetectedSystemVoice {
  final String name;
  final String locale;
  final int qualityScore;
  final bool isPremium;
  final String tierLabel; // e.g. 'Siri Enhanced', 'Windows Neural', 'Google Speech'

  const DetectedSystemVoice({
    required this.name,
    required this.locale,
    required this.qualityScore,
    required this.isPremium,
    required this.tierLabel,
  });
}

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
    defaultPitch: 1.04,
    defaultRateOffset: -0.02,
    osVoiceHints: [
      'aria',
      'jenny',
      'siri',
      'samantha',
      'ava',
      'zoe',
      'en-us-x-sfg',
      'en-us-x-tpf',
      'zira',
      'female',
    ],
    previewSample:
        'Good morning! I am Sita, your warm Koshira assistant. Today looks clear and focused—let us make it a wonderful day.',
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
    defaultPitch: 0.99,
    defaultRateOffset: 0.02,
    osVoiceHints: [
      'sonia',
      'sara',
      'allison',
      'victoria',
      'karen',
      'en-us-x-iob',
      'siri',
      'female',
    ],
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
    defaultPitch: 0.90,
    defaultRateOffset: 0.0,
    osVoiceHints: [
      'guy',
      'davis',
      'daniel',
      'alex',
      'aaron',
      'en-us-x-iom',
      'david',
      'male',
    ],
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
    defaultPitch: 0.95,
    defaultRateOffset: 0.03,
    osVoiceHints: [
      'andrew',
      'christopher',
      'tom',
      'nicky',
      'en-us-x-iol',
      'mark',
      'male',
    ],
    previewSample:
        'Hey there! I am Ram, your friendly Koshira assistant. Your habit streak is going strong—ready to knock out today\'s goals?',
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
  final bool useUserSystemVoice; // Prefer user's already-configured OS voice
  final bool respectAccessibilitySettings; // Respect OS speech rate/accessibility
  final String preferredOsVoiceName; // Optional explicit native OS voice pick
  final bool enableFallbackEngines; // Optional Kokoro -> Piper if native fails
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
  final bool wakeWordEnabled;
  final bool wakeWordStandbyActive;
  final List<String> wakePhrases;

  static const List<String> defaultWakePhrases = [
    'Hey Koshira',
    'Koshira',
    'Hey Aura',
    'Aura',
  ];

  const VoiceSystemSettings({
    this.selectedProfileId = 'sita',
    this.preferredEngine = VoiceEnginePreference.systemNative,
    this.useUserSystemVoice = true,
    this.respectAccessibilitySettings = true,
    this.preferredOsVoiceName = '',
    this.enableFallbackEngines = true,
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
    this.wakeWordEnabled = true,
    this.wakeWordStandbyActive = false,
    this.wakePhrases = defaultWakePhrases,
  });

  AuraVoiceProfile get activeProfile =>
      AuraVoiceProfile.byId(selectedProfileId);

  VoiceSystemSettings copyWith({
    String? selectedProfileId,
    VoiceEnginePreference? preferredEngine,
    bool? useUserSystemVoice,
    bool? respectAccessibilitySettings,
    String? preferredOsVoiceName,
    bool? enableFallbackEngines,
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
    bool? wakeWordEnabled,
    bool? wakeWordStandbyActive,
    List<String>? wakePhrases,
  }) =>
      VoiceSystemSettings(
        selectedProfileId: selectedProfileId ?? this.selectedProfileId,
        preferredEngine: preferredEngine ?? this.preferredEngine,
        useUserSystemVoice: useUserSystemVoice ?? this.useUserSystemVoice,
        respectAccessibilitySettings:
            respectAccessibilitySettings ?? this.respectAccessibilitySettings,
        preferredOsVoiceName: preferredOsVoiceName ?? this.preferredOsVoiceName,
        enableFallbackEngines:
            enableFallbackEngines ?? this.enableFallbackEngines,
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
        wakeWordEnabled: wakeWordEnabled ?? this.wakeWordEnabled,
        wakeWordStandbyActive:
            wakeWordStandbyActive ?? this.wakeWordStandbyActive,
        wakePhrases: wakePhrases ?? this.wakePhrases,
      );

  Map<String, dynamic> toJson() => {
        'selectedProfileId': selectedProfileId,
        'preferredEngine': preferredEngine.name,
        'useUserSystemVoice': useUserSystemVoice,
        'respectAccessibilitySettings': respectAccessibilitySettings,
        'preferredOsVoiceName': preferredOsVoiceName,
        'enableFallbackEngines': enableFallbackEngines,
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
        'wakeWordEnabled': wakeWordEnabled,
        'wakeWordStandbyActive': wakeWordStandbyActive,
        'wakePhrases': wakePhrases,
      };

  factory VoiceSystemSettings.fromJson(Map<String, dynamic> json) =>
      VoiceSystemSettings(
        selectedProfileId: json['selectedProfileId'] as String? ?? 'sita',
        preferredEngine: VoiceEnginePreference.values.firstWhere(
          (e) => e.name == json['preferredEngine'],
          orElse: () => VoiceEnginePreference.systemNative,
        ),
        useUserSystemVoice: json['useUserSystemVoice'] as bool? ?? true,
        respectAccessibilitySettings:
            json['respectAccessibilitySettings'] as bool? ?? true,
        preferredOsVoiceName: json['preferredOsVoiceName'] as String? ?? '',
        enableFallbackEngines: json['enableFallbackEngines'] as bool? ?? true,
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
        wakeWordEnabled: json['wakeWordEnabled'] as bool? ?? true,
        wakeWordStandbyActive: json['wakeWordStandbyActive'] as bool? ?? false,
        wakePhrases: (json['wakePhrases'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .where((e) => e.trim().isNotEmpty)
                .toList() ??
            defaultWakePhrases,
      );
}
