import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Settings → AI Preferences: Provider selection (Gemini Free Tier, OpenRouter,
/// OpenAI, Ollama, Local NPU / Foundry Local), Model selection, User API keys,
/// Privacy Mode & Usage Tracking.
class AiPreferencesScreen extends StatelessWidget {
  const AiPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final ai = provider.aiSettings;
    final privacy = provider.privacyMode;
    final aura = context.aura;

    return Scaffold(
      appBar: AppBar(title: const Text('AI Preferences')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Koshira Productivity Assistant',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Priority: 1) Best free online model (Google Gemini 2.5 Flash / OpenRouter free tier) '
                    '→ 2) Optional Local / NPU AI (Ollama or Snapdragon X Elite Foundry Local) '
                    '→ 3) Instant built-in on-device productivity engine.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<ExecutionPrivacyMode>(
                    initialValue: privacy,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Privacy & Execution Mode',
                    ),
                    items: ExecutionPrivacyMode.values
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(m.label, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (m) {
                      if (m != null) provider.setPrivacyMode(m);
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    privacy.explanation,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<AiProviderType>(
                    initialValue: ai.provider,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'AI Provider'),
                    items: AiProviderType.values
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(p.label, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (p) {
                      if (p != null) {
                        provider.updateAiSettings(
                          ai.copyWith(provider: p, model: p.defaultModel),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: ai.provider.recommendedModels.contains(ai.model)
                        ? ai.model
                        : ai.provider.defaultModel,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Model'),
                    items: ai.provider.recommendedModels
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(m, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (m) {
                      if (m != null) {
                        provider.updateAiSettings(ai.copyWith(model: m));
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  if (ai.provider == AiProviderType.gemini)
                    TextFormField(
                      key: const ValueKey('pref_gemini_key'),
                      initialValue: ai.geminiApiKey,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText:
                            'Google Gemini API Key (Free at aistudio.google.com)',
                      ),
                      onChanged: (v) => provider
                          .updateAiSettings(ai.copyWith(geminiApiKey: v)),
                    )
                  else if (ai.provider == AiProviderType.openrouter)
                    TextFormField(
                      key: const ValueKey('pref_openrouter_key'),
                      initialValue: ai.openrouterApiKey,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'OpenRouter API Key (supports :free models)',
                      ),
                      onChanged: (v) => provider
                          .updateAiSettings(ai.copyWith(openrouterApiKey: v)),
                    )
                  else if (ai.provider == AiProviderType.openai)
                    TextFormField(
                      key: const ValueKey('pref_openai_key'),
                      initialValue: ai.openaiApiKey,
                      obscureText: true,
                      decoration:
                          const InputDecoration(labelText: 'OpenAI API Key'),
                      onChanged: (v) => provider
                          .updateAiSettings(ai.copyWith(openaiApiKey: v)),
                    )
                  else if (ai.provider == AiProviderType.ollama)
                    TextFormField(
                      key: const ValueKey('pref_ollama_url'),
                      initialValue: ai.ollamaBaseUrl,
                      decoration: const InputDecoration(
                        labelText: 'Ollama Local Server URL',
                        hintText: 'http://127.0.0.1:11434',
                      ),
                      onChanged: (v) => provider
                          .updateAiSettings(ai.copyWith(ollamaBaseUrl: v)),
                    )
                  else
                    TextFormField(
                      key: const ValueKey('pref_npu_url'),
                      initialValue: ai.localNpuBaseUrl,
                      decoration: const InputDecoration(
                        labelText: 'Local NPU / Foundry Local OpenAI Endpoint',
                        hintText: 'http://127.0.0.1:5272/v1',
                      ),
                      onChanged: (v) => provider
                          .updateAiSettings(ai.copyWith(localNpuBaseUrl: v)),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.analytics_outlined, color: aura.primaryAccent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Usage: ${ai.totalRequests} requests · ~${ai.estimatedTokensUsed} tokens',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Settings → Voice & Wake Word Preferences:
/// Simplified 2-voice selection (Best Female Voice / Best Male Voice) +
/// Optional Wake Word ("Hey Koshira" / custom Assistant Name & Wake Phrase).
class VoicePreferencesScreen extends StatefulWidget {
  const VoicePreferencesScreen({super.key});

  @override
  State<VoicePreferencesScreen> createState() => _VoicePreferencesScreenState();
}

class _VoicePreferencesScreenState extends State<VoicePreferencesScreen> {
  late TextEditingController _nameCtrl;
  late TextEditingController _wakeCtrl;
  bool _init = false;

  @override
  void dispose() {
    if (_init) {
      _nameCtrl.dispose();
      _wakeCtrl.dispose();
    }
    super.dispose();
  }

  Future<void> _handleVoiceActivationToggle(
    BuildContext context,
    AuraProvider provider,
    bool enable,
  ) async {
    final vp = provider.voicePrefs;
    final perms = provider.permissions;

    if (!enable) {
      await provider.updateVoicePrefs(vp.copyWith(wakeWordEnabled: false));
      return;
    }

    // Microphone & Speech Recognition permissions are requested strictly on-demand
    // when the user opts into Voice Activation / Wake Phrases — never automatically.
    if (!perms.microphoneEnabled || !perms.speechRecognitionEnabled) {
      final allowed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.mic_rounded),
          title: const Text('Allow Microphone Access?'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Koshira requests Microphone and Speech Recognition access only when you enable Voice Activation, Push-to-Talk, or Wake Phrases.',
                style: TextStyle(fontSize: 13.5, height: 1.4),
              ),
              SizedBox(height: 10),
              Text(
                '• Used for wake phrases like "Hey Koshira, create a task"\n'
                '• Zero manual technical setup required\n'
                '• You can disable voice activation and revoke access anytime',
                style: TextStyle(fontSize: 12.5, height: 1.45),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Not Now'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.mic_rounded, size: 18),
              label: const Text('Allow Microphone'),
            ),
          ],
        ),
      );
      if (allowed != true) return;
      final ok = await provider.requestVoiceAndSpeechPermissions();
      if (!ok) return;
    }

    await provider.updateVoicePrefs(vp.copyWith(wakeWordEnabled: true));
  }

  Future<void> _promptInstallKokoroVoice(
    BuildContext context,
    AuraProvider provider,
  ) async {
    KokoroVoicePack selected =
        provider.voicePrefs.installedKokoroVoice ?? KokoroVoicePack.afHeart;

    final chosen = await showDialog<KokoroVoicePack>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          icon: const Icon(Icons.downloading_rounded),
          title: const Text('Install Offline Natural Voice'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose ONE Kokoro TTS neural voice pack to install. Koshira downloads only your selected voice (never both) so the base app stays small.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 12),
                ...KokoroVoicePack.values.map(
                  (pack) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setModalState(() => selected = pack),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected == pack
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: selected == pack
                                  ? Theme.of(ctx).colorScheme.primary
                                  : null,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pack.displayName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    pack.description,
                                    style: Theme.of(ctx).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Automatic fallback: if offline speech ever fails, Koshira seamlessly uses your system voice.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Keep Online Voice'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, selected),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text('Install ${selected.voiceId}'),
            ),
          ],
        ),
      ),
    );

    if (chosen == null || !context.mounted) return;
    final res = await provider.installKokoroVoicePack(chosen);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final vp = provider.voicePrefs;
    final perms = provider.permissions;
    final aura = context.aura;

    if (!_init) {
      _nameCtrl = TextEditingController(text: vp.assistantName);
      _wakeCtrl = TextEditingController(text: vp.wakePhrase);
      _init = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Voice & Wake Word Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Voice Mode',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    vp.voiceMode.subtitle,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<KoshiraVoiceMode>(
                    segments: const [
                      ButtonSegment(
                        value: KoshiraVoiceMode.onlineSystem,
                        icon: Icon(Icons.cloud_done_outlined, size: 18),
                        label: Text('Online Voice'),
                      ),
                      ButtonSegment(
                        value: KoshiraVoiceMode.offlineKokoro,
                        icon: Icon(Icons.offline_bolt_rounded, size: 18),
                        label: Text('Offline Natural Voice'),
                      ),
                    ],
                    selected: {vp.voiceMode},
                    onSelectionChanged: (set) async {
                      final nextMode = set.first;
                      if (nextMode == KoshiraVoiceMode.offlineKokoro &&
                          (!vp.kokoroEngineInstalled ||
                              vp.installedKokoroVoice == null)) {
                        await _promptInstallKokoroVoice(context, provider);
                      } else {
                        await provider.setVoiceMode(nextMode);
                      }
                    },
                  ),
                  const SizedBox(height: 14),

                  // Offline Natural Voice Pack Status & Single-Voice Management
                  if (vp.voiceMode == KoshiraVoiceMode.offlineKokoro ||
                      provider.isInstallingKokoro) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: aura.primaryAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: aura.glassBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.graphic_eq_rounded,
                                size: 18,
                                color: aura.primaryAccent,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  vp.installedKokoroVoice != null
                                      ? 'Kokoro TTS · ${vp.installedKokoroVoice!.displayName}'
                                      : 'Kokoro TTS (Not installed yet)',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            vp.installedKokoroVoice != null
                                ? 'Active default voice pack (single-voice install). Automatically falls back to system voice if unavailable.'
                                : 'Select af_heart (Female) or am_michael (Male) to install on demand.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (provider.isInstallingKokoro) ...[
                            const SizedBox(height: 10),
                            LinearProgressIndicator(
                              value: provider.kokoroInstallProgress
                                  .clamp(0.0, 1.0),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              provider.kokoroInstallStatus,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ] else ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.tonalIcon(
                                  onPressed: () =>
                                      _promptInstallKokoroVoice(context, provider),
                                  icon: const Icon(Icons.swap_horiz_rounded,
                                      size: 18),
                                  label: Text(
                                    vp.installedKokoroVoice != null
                                        ? 'Switch Voice Pack'
                                        : 'Install Voice Pack',
                                  ),
                                ),
                                if (vp.kokoroEngineInstalled)
                                  TextButton.icon(
                                    onPressed: provider.uninstallKokoroVoicePack,
                                    icon: const Icon(Icons.delete_outline_rounded,
                                        size: 18),
                                    label: const Text('Uninstall Pack'),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else ...[
                    // Existing Online / System 2-Voice Selection (preserved!)
                    SegmentedButton<KoshiraVoiceChoice>(
                      segments: const [
                        ButtonSegment(
                          value: KoshiraVoiceChoice.bestFemale,
                          icon: Icon(Icons.record_voice_over_rounded),
                          label: Text('Best Female Voice'),
                        ),
                        ButtonSegment(
                          value: KoshiraVoiceChoice.bestMale,
                          icon: Icon(Icons.record_voice_over_outlined),
                          label: Text('Best Male Voice'),
                        ),
                      ],
                      selected: {vp.voiceChoice},
                      onSelectionChanged: (set) {
                        provider.updateVoicePrefs(
                          vp.copyWith(voiceChoice: set.first),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                  ],

                  Row(
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () {
                          if (provider.isSpeaking) {
                            provider.stopSpeaking();
                          } else {
                            provider.previewVoice();
                          }
                        },
                        icon: Icon(
                          provider.isSpeaking
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        label: Text(
                          provider.isSpeaking ? 'Stop Preview' : 'Preview Voice',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          vp.activeVoiceSummary,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Speaking Speed (${(vp.speechRate * 2).toStringAsFixed(1)}x)',
                  ),
                  Slider(
                    value: vp.speechRate.clamp(0.35, 0.65),
                    min: 0.35,
                    max: 0.65,
                    onChanged: (v) =>
                        provider.updateVoicePrefs(vp.copyWith(speechRate: v)),
                  ),
                  const Divider(),
                  Text(
                    'Use Selected Voice For',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakMorningBriefing,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakMorningBriefing: v),
                    ),
                    title: const Text('Morning Briefings'),
                    subtitle: const Text(
                      'Read today\'s weather, meetings & tasks aloud',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakReminders,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakReminders: v),
                    ),
                    title: const Text('Reminders'),
                    subtitle: const Text(
                      'Announce due task, meeting & habit reminders',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakAssistantReplies,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakAssistantReplies: v),
                    ),
                    title: const Text('AI Assistant Responses'),
                    subtitle: const Text(
                      'Read completed plans & assistant confirmations aloud',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakResearchAnnouncements,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakResearchAnnouncements: v),
                    ),
                    title: const Text('Research Mode Announcements'),
                    subtitle: const Text(
                      'Announce research session starts & goals',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakDetoxMessages,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakDetoxMessages: v),
                    ),
                    title: const Text('Detox Mode Messages'),
                    subtitle: const Text(
                      'Speak supportive coaching during Detox blocks',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakFocusNotifications,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakFocusNotifications: v),
                    ),
                    title: const Text('Focus Session Notifications'),
                    subtitle: const Text(
                      'Announce focus block starts & break reminders',
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Optional Wake Word Activation Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.hearing_rounded, color: aura.primaryAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Optional Voice Activation (Wake Word)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: (perms.microphoneEnabled
                              ? aura.googleBadge
                              : aura.primaryAccent)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          perms.microphoneEnabled
                              ? Icons.mic_rounded
                              : Icons.mic_off_rounded,
                          size: 16,
                          color: perms.microphoneEnabled
                              ? aura.googleBadge
                              : aura.primaryAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            perms.microphoneEnabled
                                ? 'Microphone access granted on-demand for Voice Activation.'
                                : 'Microphone is not requested automatically — only asked if you enable voice activation below.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        if (perms.microphoneEnabled)
                          TextButton(
                            onPressed: () async {
                              await provider.updateVoicePrefs(
                                vp.copyWith(wakeWordEnabled: false),
                              );
                              await provider.updatePermissions(
                                perms.copyWith(microphoneEnabled: false),
                              );
                            },
                            child: const Text('Revoke'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.wakeWordEnabled,
                    onChanged: (v) =>
                        _handleVoiceActivationToggle(context, provider, v),
                    title: const Text('Enable Wake Phrase Activation'),
                    subtitle: const Text(
                      'Optional — requests microphone permission only when turned on.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Assistant Name',
                      hintText: 'Koshira',
                    ),
                    onChanged: (v) {
                      final clean = v.trim().isEmpty ? 'Koshira' : v.trim();
                      provider.updateVoicePrefs(
                        vp.copyWith(assistantName: clean),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _wakeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Wake Phrase',
                      hintText: 'Hey Koshira',
                    ),
                    onChanged: (v) {
                      final clean =
                          v.trim().isEmpty ? 'Hey Koshira' : v.trim();
                      provider.updateVoicePrefs(vp.copyWith(wakePhrase: clean));
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Supported commands: Create task · Create reminder · Mark complete · Review day · Review schedule · Plan week',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
