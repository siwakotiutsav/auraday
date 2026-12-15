import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/ai_assistant_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import 'voice_studio_screen.dart';

class AiAssistantScreen extends StatefulWidget {
  final VoidCallback? onJumpToFocus;

  const AiAssistantScreen({super.key, this.onJumpToFocus});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  static const List<String> _orchestratorExamples = [
    'Plan my week.',
    "What's most important today?",
    'Move low priority tasks.',
    'Create a study schedule.',
    'Generate focus blocks.',
    'Prepare for my deadline.',
  ];

  AiActionType _selectedAction = AiActionType.planMyWeek;
  final _promptCtrl = TextEditingController();
  bool _showSettings = false;

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final ai = provider.aiSettings;
    final vs = provider.voiceSettings;
    final profile = provider.activeVoiceProfile;
    final resp = provider.lastAiResponse;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Koshira AI Assistant',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      'Productivity Orchestrator · ${ai.provider.label} · Voice: ${profile.name}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => setState(() => _showSettings = !_showSettings),
                icon: Icon(
                  _showSettings ? Icons.auto_awesome_rounded : Icons.tune_rounded,
                  size: 18,
                ),
                label: Text(_showSettings ? 'Assistant' : 'AI Settings'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // AI Voice Mode Bar (Voice-Enabled vs Text-Only + Mute + Voice Profile Picker)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    avatar: Icon(
                      vs.aiVoiceEnabled
                          ? Icons.record_voice_over_rounded
                          : Icons.text_fields_rounded,
                      size: 16,
                    ),
                    label: Text(
                      vs.aiVoiceEnabled ? 'Voice Mode On' : 'Text-Only Mode',
                    ),
                    selected: vs.aiVoiceEnabled,
                    onSelected: (v) => provider.updateVoiceSettings(
                      vs.copyWith(aiVoiceEnabled: v),
                    ),
                  ),
                  FilterChip(
                    avatar: Icon(
                      vs.aiMuted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      size: 16,
                    ),
                    label: Text(vs.aiMuted ? 'Muted' : 'Unmuted'),
                    selected: vs.aiMuted,
                    onSelected: (v) {
                      if (v) provider.stopMorningBriefing();
                      provider.updateVoiceSettings(vs.copyWith(aiMuted: v));
                    },
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.spatial_audio_off_rounded, size: 16),
                    label: Text('Voice: ${profile.name}'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const VoiceStudioScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          if (_showSettings)
            _AiSettingsPanel(provider: provider)
          else ...[
            // Quick Orchestrator Command Examples (Action-Focused)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.hub_rounded,
                            size: 18, color: aura.primaryAccent),
                        const SizedBox(width: 8),
                        Text(
                          'AI Productivity Orchestrator',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Focused strictly on schedule planning, time blocking, focus sessions, tasks, habits, deadlines & calendar optimization.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _orchestratorExamples
                          .map(
                            (ex) => ActionChip(
                              avatar: Icon(Icons.bolt_rounded,
                                  size: 15, color: aura.primaryAccent),
                              label: Text(ex, style: const TextStyle(fontSize: 12)),
                              onPressed: provider.isAiBusy
                                  ? null
                                  : () {
                                      _promptCtrl.text = ex;
                                      provider.runOrchestratorPrompt(ex);
                                    },
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Orchestrator Capability Chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AiActionType.values.map((action) {
                final selected = action == _selectedAction;
                return ChoiceChip(
                  selected: selected,
                  selectedColor: aura.primaryAccent.withValues(alpha: 0.24),
                  label: Text(action.title),
                  onSelected: (_) => setState(() => _selectedAction = action),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedAction.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _promptCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: _selectedAction.promptHint,
                        prefixIcon: Icon(
                          Icons.auto_awesome_rounded,
                          color: aura.primaryAccent,
                        ),
                        suffixIcon: IconButton(
                          tooltip: 'Speak prompt to AI',
                          icon: Icon(
                            provider.isListeningForVoice
                                ? Icons.hearing_rounded
                                : Icons.mic_rounded,
                            color: aura.primaryAccent,
                          ),
                          onPressed: () async {
                            final heard = await provider.listenWithMicrophone();
                            if (heard != null && heard.isNotEmpty) {
                              _promptCtrl.text = heard;
                              await provider.runOrchestratorPrompt(heard);
                            }
                          },
                        ),
                      ),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty && !provider.isAiBusy) {
                          provider.runOrchestratorPrompt(v);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: provider.isAiBusy
                                ? null
                                : () {
                                    final typed = _promptCtrl.text.trim();
                                    if (typed.isNotEmpty &&
                                        AiAssistantService
                                                .classifyProductivityRequest(
                                                    typed) !=
                                            null) {
                                      provider.runOrchestratorPrompt(typed);
                                    } else {
                                      provider.runAiAction(
                                        _selectedAction,
                                        userInput: typed,
                                      );
                                    }
                                  },
                            icon: provider.isAiBusy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.bolt_rounded),
                            label: Text(
                              provider.isAiBusy
                                  ? 'Orchestrating...'
                                  : 'Run ${_selectedAction.title}',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            if (resp != null) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded,
                              size: 18, color: aura.primaryAccent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              resp.providerUsed,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(color: aura.primaryAccent),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Listen / Replay / Stop controls using Unified Voice Profile
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () {
                              if (provider.isSpeakingBriefing) {
                                provider.stopMorningBriefing();
                              } else {
                                provider.speakText(resp.text);
                              }
                            },
                            icon: Icon(
                              provider.isSpeakingBriefing
                                  ? Icons.stop_rounded
                                  : Icons.volume_up_rounded,
                              size: 18,
                            ),
                            label: Text(
                              provider.isSpeakingBriefing
                                  ? 'Stop'
                                  : 'Listen (${profile.name})',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => provider.speakText(resp.text),
                            icon: const Icon(Icons.replay_rounded, size: 16),
                            label: const Text('Replay'),
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      SelectableText(
                        resp.text,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(height: 1.5),
                      ),
                      if (resp.hasExecutableActions) ...[
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (resp.suggestedTasks.isNotEmpty)
                              FilledButton.icon(
                                onPressed: () async {
                                  final added = await provider
                                      .applyAiSuggestedTasks(
                                          resp.suggestedTasks);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Added $added AI-generated task(s) to To-Do!',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.playlist_add_check_rounded),
                                label: Text(
                                  'Add ${resp.suggestedTasks.length} Task(s)',
                                ),
                              ),
                            if (resp.suggestedTimeBlocks.isNotEmpty)
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  final added = await provider
                                      .applyAiTimeBlocks(
                                          resp.suggestedTimeBlocks);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Scheduled $added Deep Work focus block(s) on your Calendar!',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.event_available_rounded),
                                label: Text(
                                  'Add ${resp.suggestedTimeBlocks.length} Focus Block(s) to Calendar',
                                ),
                              ),
                            if (resp.taskReschedules.isNotEmpty)
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  final moved = await provider
                                      .applyAiTaskReschedules(
                                          resp.taskReschedules);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Rescheduled $moved low-priority task(s) to later this week!',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.low_priority_rounded),
                                label: Text(
                                  'Reschedule ${resp.taskReschedules.length} Low-Priority Task(s)',
                                ),
                              ),
                            if (resp.recommendedFocus != null)
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final rec = await provider
                                      .startAiRecommendedFocusSession(
                                    override: resp.recommendedFocus,
                                  );
                                  widget.onJumpToFocus?.call();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Started ${rec.minutes}m ${rec.mode.label} on "${rec.taskTitle}"!',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.timer_rounded, size: 18),
                                label: Text(
                                  'Start ${resp.recommendedFocus!.minutes}m ${resp.recommendedFocus!.mode.label}',
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _AiSettingsPanel extends StatelessWidget {
  final AuraProvider provider;

  const _AiSettingsPanel({required this.provider});

  @override
  Widget build(BuildContext context) {
    final ai = provider.aiSettings;
    final vs = provider.voiceSettings;
    final aura = context.aura;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('AI Provider & Model Settings',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Default uses Google Gemini Free Tier (gemini-2.5-flash). Switch providers anytime or run 100% locally with Ollama.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<ExecutionPrivacyMode>(
              initialValue: vs.privacyMode,
              decoration:
                  const InputDecoration(labelText: 'Privacy & Execution Mode'),
              items: ExecutionPrivacyMode.values
                  .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                  .toList(),
              onChanged: (m) {
                if (m != null) {
                  provider.updateVoiceSettings(vs.copyWith(privacyMode: m));
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<AiProviderType>(
              initialValue: ai.provider,
              decoration: const InputDecoration(labelText: 'AI Provider'),
              items: AiProviderType.values
                  .map(
                    (p) => DropdownMenuItem(value: p, child: Text(p.label)),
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
              decoration: const InputDecoration(labelText: 'Model'),
              items: ai.provider.recommendedModels
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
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
                key: const ValueKey('gemini_key'),
                initialValue: ai.geminiApiKey,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Google Gemini API Key (Free at aistudio.google.com)',
                ),
                onChanged: (v) =>
                    provider.updateAiSettings(ai.copyWith(geminiApiKey: v)),
              )
            else if (ai.provider == AiProviderType.openai)
              TextFormField(
                key: const ValueKey('openai_key'),
                initialValue: ai.openaiApiKey,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'OpenAI API Key'),
                onChanged: (v) =>
                    provider.updateAiSettings(ai.copyWith(openaiApiKey: v)),
              )
            else if (ai.provider == AiProviderType.openrouter)
              TextFormField(
                key: const ValueKey('openrouter_key'),
                initialValue: ai.openrouterApiKey,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'OpenRouter API Key'),
                onChanged: (v) =>
                    provider.updateAiSettings(ai.copyWith(openrouterApiKey: v)),
              )
            else
              TextFormField(
                key: const ValueKey('ollama_url'),
                initialValue: ai.ollamaBaseUrl,
                decoration: const InputDecoration(
                  labelText: 'Ollama Local Server URL',
                  hintText: 'http://127.0.0.1:11434',
                ),
                onChanged: (v) =>
                    provider.updateAiSettings(ai.copyWith(ollamaBaseUrl: v)),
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
                      'Usage Tracking: ${ai.totalRequests} requests · ~${ai.estimatedTokensUsed} tokens used',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
