import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../screens/voice_studio_screen.dart';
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
    'Create a task to finish my physics report tomorrow.',
    'Remind me to call Rabina at 6 PM.',
    'Mark grocery shopping complete.',
    'What meetings do I have today?',
    'Move my dentist appointment to Friday.',
    'Add a study session every weekday at 7 PM.',
    'How many tasks are overdue?',
    'Create a habit for walking 30 minutes daily.',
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
    await context.read<AuraProvider>().executeVoiceCommand(trimmed);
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
                        'AuraDay Voice Assistant',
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
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _cmdCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Speak or type a command...',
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
                          '${profile.name} replied:',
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
