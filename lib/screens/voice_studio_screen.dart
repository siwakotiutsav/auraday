import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/voice_briefing_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

class VoiceStudioScreen extends StatefulWidget {
  const VoiceStudioScreen({super.key});

  @override
  State<VoiceStudioScreen> createState() => _VoiceStudioScreenState();
}

class _VoiceStudioScreenState extends State<VoiceStudioScreen> {
  int _cachedFiles = 0;
  final _wakePhraseCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadVoiceInfo();
  }

  @override
  void dispose() {
    _wakePhraseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadVoiceInfo() async {
    final provider = context.read<AuraProvider>();
    await provider.refreshDetectedNativeVoices();
    final count = await provider.voiceCacheFileCount();
    if (mounted) setState(() => _cachedFiles = count);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final vs = provider.voiceSettings;
    final active = vs.activeProfile;
    final detected = provider.detectedNativeVoices;
    final premiumCount = detected.where((v) => v.isPremium).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Koshira Voice & Privacy Studio'),
        actions: [
          if (provider.isSpeakingBriefing)
            IconButton(
              icon: const Icon(Icons.stop_circle_rounded),
              tooltip: 'Stop Voice',
              onPressed: provider.stopMorningBriefing,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
        children: [
          // Active Native-First Voice Banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: aura.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white.withValues(alpha: 0.22),
                  child: Icon(
                    active.gender == VoiceGender.female
                        ? Icons.record_voice_over_rounded
                        : Icons.spatial_audio_off_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Unified Assistant Voice: ${active.name}',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${VoiceBriefingService.nativePlatformPriorityLabel()} · Zero downloads required',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 1. Native System Voice & Accessibility Card
          Text('Native Operating System Voice',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.verified_rounded,
                          size: 20, color: aura.googleBadge),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${VoiceBriefingService.nativePlatformPriorityLabel()} ($premiumCount premium detected)',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Re-scan OS voices',
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        onPressed: _loadVoiceInfo,
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vs.useUserSystemVoice,
                    onChanged: (v) => provider.updateVoiceSettings(
                      vs.copyWith(useUserSystemVoice: v),
                    ),
                    title: const Text('Prefer User\'s System Voice'),
                    subtitle: const Text(
                      'Uses your OS\'s highest-quality installed voice automatically (Siri, Google/Gemini, Windows Neural, or Linux System TTS).',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vs.respectAccessibilitySettings,
                    onChanged: (v) => provider.updateVoiceSettings(
                      vs.copyWith(respectAccessibilitySettings: v),
                    ),
                    title: const Text('Respect OS Accessibility Voice Settings'),
                    subtitle: const Text(
                      'Honors speech rate and pitch preferences already configured in your OS accessibility settings.',
                    ),
                  ),
                  if (detected.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: detected
                              .any((v) => v.name == vs.preferredOsVoiceName)
                          ? vs.preferredOsVoiceName
                          : '',
                      decoration: const InputDecoration(
                        labelText: 'Detected Device Voice Override',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text(
                            'Automatic (Best Premium OS Voice)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ...detected.take(15).map(
                              (v) => DropdownMenuItem(
                                value: v.name,
                                child: Text(
                                  '${v.name} · ${v.tierLabel}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                      ],
                      onChanged: (val) => provider.updateVoiceSettings(
                        vs.copyWith(preferredOsVoiceName: val ?? ''),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text('Speed: ${vs.speed.toStringAsFixed(2)}x'),
                  Slider(
                    value: vs.speed.clamp(0.5, 1.75),
                    min: 0.5,
                    max: 1.75,
                    divisions: 25,
                    onChanged: (v) =>
                        provider.updateVoiceSettings(vs.copyWith(speed: v)),
                  ),
                  Text('Volume: ${(vs.volume * 100).round()}%'),
                  Slider(
                    value: vs.volume.clamp(0.0, 1.0),
                    min: 0.0,
                    max: 1.0,
                    divisions: 20,
                    onChanged: (v) =>
                        provider.updateVoiceSettings(vs.copyWith(volume: v)),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // 2. Koshira Voice Profiles (Sita, Rabina, Utsav, Ram)
          Text('Koshira Voice Profiles',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          ...AuraVoiceProfile.builtInProfiles.map((profile) {
            final selected = vs.selectedProfileId == profile.id;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: selected ? aura.primaryAccent : aura.glassBorder,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor:
                              aura.primaryAccent.withValues(alpha: 0.16),
                          foregroundColor: aura.primaryAccent,
                          child: Text(
                            profile.name[0],
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    profile.name,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: aura.primaryAccent
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        profile.tagline,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: aura.primaryAccent,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                profile.description,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => provider.previewVoiceProfile(profile),
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Preview Voice'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: selected
                              ? null
                              : () => provider.selectVoiceProfile(profile.id),
                          icon: Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 18,
                          ),
                          label: Text(selected ? 'Active Voice' : 'Use Voice'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 16),

          // 3. Optional Fallback Engines (Only used if Native OS Voice unavailable)
          Card(
            child: ExpansionTile(
              title: const Text('Optional Fallback Engines (Kokoro / Piper)'),
              subtitle: Text(
                'Used only if native OS voices are unavailable · Last engine: ${provider.lastVoiceEngineUsed}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: vs.enableFallbackEngines,
                  onChanged: (v) => provider.updateVoiceSettings(
                    vs.copyWith(enableFallbackEngines: v),
                  ),
                  title: const Text('Enable Automatic Kokoro → Piper Fallback'),
                  subtitle: const Text(
                    'Only triggered if your OS has no working native speech engine.',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<VoiceEnginePreference>(
                  isExpanded: true,
                  initialValue: vs.preferredEngine,
                  decoration: const InputDecoration(
                    labelText: 'Engine Preference',
                    isDense: true,
                  ),
                  items: VoiceEnginePreference.values
                      .map(
                        (e) => DropdownMenuItem(
                          value: e,
                          child: Text(
                            e.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      provider.updateVoiceSettings(
                        vs.copyWith(preferredEngine: v),
                      );
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: vs.kokoroEndpoint,
                  decoration: const InputDecoration(
                    labelText: 'Kokoro Fallback Endpoint (Optional)',
                    hintText: 'http://127.0.0.1:8880',
                    isDense: true,
                  ),
                  onChanged: (v) => provider
                      .updateVoiceSettings(vs.copyWith(kokoroEndpoint: v)),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: vs.piperModelsDir,
                  decoration: const InputDecoration(
                    labelText: 'Piper ONNX Models Folder (Optional)',
                    hintText: r'C:\piper\models or /usr/share/piper',
                    isDense: true,
                  ),
                  onChanged: (v) => provider
                      .updateVoiceSettings(vs.copyWith(piperModelsDir: v)),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: vs.enableCaching,
                  onChanged: (v) => provider
                      .updateVoiceSettings(vs.copyWith(enableCaching: v)),
                  title: const Text('Cache Fallback Audio Offline'),
                  subtitle: Text('$_cachedFiles cached fallback clip(s)'),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      await provider.clearVoiceCache();
                      await _loadVoiceInfo();
                    },
                    icon: const Icon(Icons.cleaning_services_rounded, size: 16),
                    label: const Text('Clear Fallback Cache'),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 3.5 Wake Word Support (Hey Aura, Aura, Custom Wake Phrases)
          Text('Wake Word Support',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vs.wakeWordEnabled,
                    onChanged: (v) => provider.updateVoiceSettings(
                      vs.copyWith(wakeWordEnabled: v),
                    ),
                    title: const Text('Enable Wake Word Detection'),
                    subtitle: const Text(
                      'Workflow: Wake Word → Listen → Execute → Confirm (e.g., "Hey Aura, remind me to submit my paper Friday.")',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vs.wakeWordStandbyActive,
                    onChanged: vs.wakeWordEnabled
                        ? provider.setWakeWordStandby
                        : null,
                    title: const Text('Hands-Free Wake Standby'),
                    subtitle: const Text(
                      'Keep Koshira ready for spoken wake phrases.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: vs.wakePhrases
                        .map(
                          (phrase) => InputChip(
                            avatar: Icon(
                              Icons.hearing_rounded,
                              size: 16,
                              color: aura.primaryAccent,
                            ),
                            label: Text(phrase),
                            onDeleted: vs.wakePhrases.length > 1
                                ? () => provider.removeWakePhrase(phrase)
                                : null,
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _wakePhraseCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Add Custom Wake Phrase',
                            hintText: 'e.g., Okay Aura, Hey Sita',
                            isDense: true,
                          ),
                          onSubmitted: (v) async {
                            await provider.addCustomWakePhrase(v);
                            _wakePhraseCtrl.clear();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: () async {
                          await provider
                              .addCustomWakePhrase(_wakePhraseCtrl.text);
                          _wakePhraseCtrl.clear();
                        },
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 4. Privacy & Execution Modes (Local Only, Hybrid, Cloud Enhanced)
          Text('Privacy & Execution Mode',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: ExecutionPrivacyMode.values.map((mode) {
                final selected = vs.privacyMode == mode;
                return ListTile(
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? aura.primaryAccent : null,
                  ),
                  title: Text(
                    mode.label,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(mode.description),
                  onTap: () => provider.updateVoiceSettings(
                    vs.copyWith(privacyMode: mode),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
