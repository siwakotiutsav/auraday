import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/device_bridge.dart';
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
                    'Koshira AI & Gemini Settings',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Supports unrestricted general-purpose Gemini conversations (science, coding, exams, research, ideas) plus validated Koshira actions. Default free-tier model: gemini-2.5-flash (auto-fallback to gemini-2.5-flash-lite on quota limits).',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: aura.glassBorder),
                    ),
                    child: const Text(
                      'Privacy: Prompts are sent to Gemini servers only when you ask a cloud AI question. Koshira NEVER uploads your full database — only scoped task/calendar context needed for workspace commands is included.',
                      style: TextStyle(fontSize: 12, height: 1.35),
                    ),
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
                  if (ai.provider == AiProviderType.gemini) ...[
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
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: provider.isCheckingGeminiModels
                              ? null
                              : () => provider.checkGeminiModels(),
                          icon: provider.isCheckingGeminiModels
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.verified_outlined, size: 16),
                          label: const Text('Check Model Availability'),
                        ),
                      ],
                    ),
                    if (provider.lastModelCheck != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        provider.lastModelCheck!.message,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: provider.lastModelCheck!.ok
                                  ? aura.googleBadge
                                  : Colors.orangeAccent,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ] else if (ai.provider == AiProviderType.openrouter)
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
                    'Voice Type',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Device Voice is active by default. Koshira Female (af_heart) and Koshira Male (am_michael) preload on startup when selected for fast offline neural speech and NEVER silently fall back to Device Voice.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  ...KoshiraVoiceType.values.map((type) {
                    final selected = vp.voiceType == type;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? aura.primaryAccent.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? aura.primaryAccent
                              : aura.glassBorder,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => provider.setVoiceType(type),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                selected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: selected ? aura.primaryAccent : null,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      type.label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      type.subtitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),

                  if (vp.voiceType == KoshiraVoiceType.deviceSystem) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: KoshiraVoiceChoice.values.map((choice) {
                        return ChoiceChip(
                          label: Text(choice.label),
                          selected: vp.voiceChoice == choice,
                          onSelected: (_) => provider.updateVoicePrefs(
                            vp.copyWith(voiceChoice: choice),
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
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
                          provider.isSpeaking ? 'Stop' : 'Preview Voice',
                        ),
                      ),
                      if (provider.isSpeaking)
                        OutlinedButton.icon(
                          onPressed: () {
                            if (provider.isSpeechPaused) {
                              provider.resumeSpeaking();
                            } else {
                              provider.pauseSpeaking();
                            }
                          },
                          icon: Icon(
                            provider.isSpeechPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            size: 18,
                          ),
                          label: Text(
                            provider.isSpeechPaused ? 'Resume' : 'Pause',
                          ),
                        ),
                      Chip(
                        avatar: Icon(
                          provider.kokoroReadiness == KokoroReadinessState.ready
                              ? Icons.check_circle_rounded
                              : provider.kokoroReadiness ==
                                      KokoroReadinessState.loading
                                  ? Icons.hourglass_top_rounded
                                  : provider.kokoroReadiness ==
                                          KokoroReadinessState.error
                                      ? Icons.error_outline_rounded
                                      : Icons.circle_outlined,
                          size: 16,
                          color: provider.kokoroReadiness ==
                                  KokoroReadinessState.error
                              ? Colors.orangeAccent
                              : aura.primaryAccent,
                        ),
                        label: Text(provider.kokoroReadiness.label),
                      ),
                    ],
                  ),
                  if (provider.lastSpeechError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.redAccent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            provider.lastSpeechError!.message,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () => provider.retryLastSpeech(),
                                icon: const Icon(Icons.refresh_rounded, size: 16),
                                label: const Text('Retry'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    provider.switchToDeviceVoiceAndRetry(),
                                icon: const Icon(
                                  Icons.record_voice_over_outlined,
                                  size: 16,
                                ),
                                label: const Text('Switch to Device Voice'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: aura.glassBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Engine: ${provider.voiceService.lastUsedEngine}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          provider.voiceService.lastDiagnostic,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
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
                    value: vp.speakAssistantReplies,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakAssistantReplies: v),
                    ),
                    title: const Text('AI Responses'),
                    subtitle: const Text(
                      'Read completed plans & assistant confirmations aloud',
                    ),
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
                    value: vp.speakTaskReminders,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakTaskReminders: v),
                    ),
                    title: const Text('Task Reminders'),
                    subtitle: const Text(
                      'Announce due tasks & daily habit reminders',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakMeetingReminders,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakMeetingReminders: v),
                    ),
                    title: const Text('Meeting Reminders'),
                    subtitle: const Text(
                      'Announce upcoming Google & Outlook meetings',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakFocusNotifications,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakFocusNotifications: v),
                    ),
                    title: const Text('Focus Notifications'),
                    subtitle: const Text(
                      'Announce focus session starts & break reminders',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakResearchAnnouncements,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakResearchAnnouncements: v),
                    ),
                    title: const Text('Research Mode Updates'),
                    subtitle: const Text(
                      'Announce research session starts & milestone goals',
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
                    title: const Text('Enable Offline Wake Phrase (Sherpa-ONNX KWS)'),
                    subtitle: Text(
                      'Dedicated 5 MB offline keyword spotter · Pipeline: ${provider.voicePipelineStage.label}',
                    ),
                  ),
                  if (provider.isWakeWordListening) ...[
                    Row(
                      children: [
                        Icon(
                          Icons.graphic_eq_rounded,
                          size: 16,
                          color: aura.googleBadge,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: (provider.micActivityLevel * 4).clamp(0.05, 1.0),
                            minHeight: 5,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.confirmVoiceTranscript,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(confirmVoiceTranscript: v),
                    ),
                    title: const Text('Review Recognized Text Before Executing'),
                    subtitle: const Text(
                      'Shows offline Sherpa-ONNX transcription so you can edit errors before running.',
                    ),
                  ),
                  Builder(
                    builder: (_) {
                      final bgCap = DeviceBridge.backgroundWakeWordCapability();
                      return SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: vp.backgroundWakeWordEnabled && bgCap.supported,
                        onChanged: (!vp.wakeWordEnabled || !bgCap.supported)
                            ? null
                            : (v) => provider.updateVoicePrefs(
                                  vp.copyWith(backgroundWakeWordEnabled: v),
                                ),
                        title: const Text('Background Wake-Word Listening (Optional)'),
                        subtitle: Text(bgCap.description),
                      );
                    },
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
