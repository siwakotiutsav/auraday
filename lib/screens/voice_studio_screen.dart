import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

class VoiceStudioScreen extends StatefulWidget {
  const VoiceStudioScreen({super.key});

  @override
  State<VoiceStudioScreen> createState() => _VoiceStudioScreenState();
}

class _VoiceStudioScreenState extends State<VoiceStudioScreen> {
  int _cachedFiles = 0;

  @override
  void initState() {
    super.initState();
    _refreshCacheCount();
  }

  Future<void> _refreshCacheCount() async {
    final count = await context.read<AuraProvider>().voiceCacheFileCount();
    if (mounted) setState(() => _cachedFiles = count);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final vs = provider.voiceSettings;
    final active = vs.activeProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AuraDay Voice & Privacy Studio'),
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
          // Active Voice Banner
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
                        '${active.tagline} · Used for Briefings, AI, Calendar, Weather & Reminders',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // 1. AuraDay Voice Profiles (Sita, Rabina, Utsav, Ram)
          Text('AuraDay Voice Profiles',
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
                                  Container(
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
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: aura.primaryAccent,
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
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => provider.previewVoiceProfile(profile),
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Preview Voice'),
                        ),
                        const SizedBox(width: 8),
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

          const SizedBox(height: 18),

          // 2. Speed, Volume & Neural Engine (Kokoro / Piper / Device)
          Text('Natural Voice Engine & Controls',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<VoiceEnginePreference>(
                    initialValue: vs.preferredEngine,
                    decoration: const InputDecoration(
                      labelText: 'Primary TTS Engine',
                    ),
                    items: VoiceEnginePreference.values
                        .map(
                          (e) =>
                              DropdownMenuItem(value: e, child: Text(e.label)),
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
                  const SizedBox(height: 6),
                  Text(
                    vs.preferredEngine.subtitle,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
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
                  const Divider(),
                  TextFormField(
                    initialValue: vs.kokoroEndpoint,
                    decoration: const InputDecoration(
                      labelText: 'Kokoro Local TTS Endpoint (Offline)',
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
                      labelText: 'Piper ONNX Models Folder (Optional Offline)',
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
                    title: const Text('Cache Synthesized Audio Offline'),
                    subtitle: Text(
                      '$_cachedFiles cached audio clip(s) · Last engine: ${provider.lastVoiceEngineUsed}',
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () async {
                        await provider.clearVoiceCache();
                        await _refreshCacheCount();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Cleared cached voice audio clips'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.cleaning_services_rounded, size: 16),
                      label: const Text('Clear Voice Cache'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 3. Privacy & Execution Modes (Local Only, Hybrid, Cloud Enhanced)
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
