import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../screens/voice_studio_screen.dart';
import '../services/voice_command_engine.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

void showVoiceAssistantSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => const _VoiceAssistantSheet(),
  );
}

class _VoiceAssistantSheet extends StatefulWidget {
  const _VoiceAssistantSheet();

  @override
  State<_VoiceAssistantSheet> createState() => _VoiceAssistantSheetState();
}

class _VoiceAssistantSheetState extends State<_VoiceAssistantSheet> {
  final _cmdCtrl = TextEditingController();

  static const _exampleCommands = [
    'Hey Koshira, remind me to submit my paper Friday.',
    "Hey Aura, what's most important today?",
    'Koshira, move low priority tasks.',
    'Hey Koshira, generate focus blocks.',
    'Aura, prepare for my deadline.',
    'Start a deep work session.',
    'Create a task to finish my physics report tomorrow.',
    'Plan my week.',
  ];

  @override
  void dispose() {
    _cmdCtrl.dispose();
    super.dispose();
  }

  Future<void> _runCommand(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _cmdCtrl.text = trimmed;
    await context.read<AuraProvider>().processWakeWordUtterance(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final profile = provider.activeVoiceProfile;
    final outcome = provider.lastVoiceCommandOutcome;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 18,
        bottom: MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: aura.primaryAccent.withValues(alpha: 0.18),
                  foregroundColor: aura.primaryAccent,
                  child: const Icon(Icons.mic_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Koshira Voice Assistant',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        'Speaking as ${profile.name} (${profile.tagline})',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const VoiceStudioScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: const Text('Voices'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Wake Word -> Listen -> Execute -> Confirm Pipeline Bar
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: aura.primaryAccent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: aura.glassBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.hearing_rounded,
                          size: 16, color: aura.primaryAccent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Wake Phrases: ${provider.voiceSettings.wakePhrases.join(" · ")}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Switch(
                        value: provider.voiceSettings.wakeWordStandbyActive,
                        onChanged: provider.setWakeWordStandby,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _StagePill(
                        label: '1. Wake Word',
                        active: provider.wakeWorkflowStage ==
                                WakeWordWorkflowStage.wakeWordDetected ||
                            provider.lastWakePhraseTriggered.isNotEmpty,
                      ),
                      _StagePill(
                        label: '2. Listen',
                        active: provider.wakeWorkflowStage ==
                                WakeWordWorkflowStage.listening ||
                            provider.isListeningForVoice,
                      ),
                      _StagePill(
                        label: '3. Execute',
                        active: provider.wakeWorkflowStage ==
                            WakeWordWorkflowStage.executing,
                      ),
                      _StagePill(
                        label: '4. Confirm',
                        active: provider.wakeWorkflowStage ==
                            WakeWordWorkflowStage.confirmed,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _cmdCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Say "Hey Koshira, ..." or type a command...',
                      prefixIcon: Icon(Icons.graphic_eq_rounded),
                    ),
                    onSubmitted: _runCommand,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: provider.isListeningForVoice
                      ? null
                      : () async {
                          final heard = await provider.listenWithMicrophone();
                          if (heard != null && heard.isNotEmpty) {
                            await _runCommand(heard);
                          } else if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'No microphone speech captured — tap any example command or type above.',
                                ),
                              ),
                            );
                          }
                        },
                  icon: Icon(
                    provider.isListeningForVoice
                        ? Icons.hearing_rounded
                        : Icons.mic_rounded,
                  ),
                  label: Text(
                    provider.isListeningForVoice ? 'Listening...' : 'Speak',
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  tooltip: 'Execute command',
                  onPressed: () => _runCommand(_cmdCtrl.text),
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
            if (outcome != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: aura.primaryAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: aura.glassBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          outcome.succeeded
                              ? Icons.check_circle_rounded
                              : Icons.info_outline_rounded,
                          size: 18,
                          color: outcome.succeeded
                              ? aura.googleBadge
                              : aura.warmHighlight,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          outcome.triggeredWakePhrase != null
                              ? '${profile.name} (${outcome.triggeredWakePhrase}):'
                              : '${profile.name} replied:',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(
                            provider.isSpeakingBriefing
                                ? Icons.stop_rounded
                                : Icons.replay_rounded,
                            size: 18,
                          ),
                          tooltip: 'Replay / Stop',
                          onPressed: () {
                            if (provider.isSpeakingBriefing) {
                              provider.stopMorningBriefing();
                            } else {
                              provider.replayLastSpoken();
                            }
                          },
                        ),
                      ],
                    ),
                    Text(outcome.confirmationSpeech),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text('Try a Voice Command',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _exampleCommands
                  .map(
                    (ex) => ActionChip(
                      avatar: const Icon(Icons.mic_none_rounded, size: 14),
                      label: Text(ex, style: const TextStyle(fontSize: 12)),
                      onPressed: () => _runCommand(ex),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _StagePill extends StatelessWidget {
  final String label;
  final bool active;

  const _StagePill({required this.label, required this.active});

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: active
            ? aura.primaryAccent.withValues(alpha: 0.24)
            : aura.glassBorder.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: active ? FontWeight.w800 : FontWeight.w500,
          color: active ? aura.primaryAccent : null,
        ),
      ),
    );
  }
}
