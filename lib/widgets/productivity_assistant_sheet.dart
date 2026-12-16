import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Opens the primary **Koshira Productivity Assistant** modal workspace from
/// the draggable floating purple AI button.
Future<void> showProductivityAssistantSheet(
  BuildContext context, {
  VoidCallback? onJumpToFocus,
  VoidCallback? onOpenAiSettings,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ProductivityAssistantSheet(
      onJumpToFocus: onJumpToFocus,
      onOpenAiSettings: onOpenAiSettings,
    ),
  );
}

class ProductivityAssistantSheet extends StatefulWidget {
  final VoidCallback? onJumpToFocus;
  final VoidCallback? onOpenAiSettings;

  const ProductivityAssistantSheet({
    super.key,
    this.onJumpToFocus,
    this.onOpenAiSettings,
  });

  @override
  State<ProductivityAssistantSheet> createState() =>
      _ProductivityAssistantSheetState();
}

class _ProductivityAssistantSheetState
    extends State<ProductivityAssistantSheet> {
  final _controller = TextEditingController();
  bool _running = false;

  static const _quickActions = [
    'Plan my week',
    'Review my day',
    'Create a study schedule',
    'Create a reminder',
    'Move low priority tasks',
    'Generate focus blocks',
    'Create habit',
    'Show overdue tasks',
    'Summarize tomorrow',
    'Suggest priorities',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit([String? override]) async {
    final text = (override ?? _controller.text).trim();
    if (text.isEmpty || _running) return;
    if (text == 'Create a reminder') {
      _controller.text = 'Remind me to ';
      return;
    }
    if (text == 'Create habit') {
      _controller.text = 'Create a habit for ';
      return;
    }
    setState(() => _running = true);
    try {
      await context.read<AuraProvider>().executeProductivityCommand(text);
      _controller.clear();
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final last = provider.lastAssistantCommandOutcome;
    final aiResp = provider.lastAiResponse;
    final vp = provider.voicePrefs;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
        decoration: BoxDecoration(
          color: aura.cardBackground,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: aura.glassBorder),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [aura.primaryAccent, const Color(0xFF5B21B6)],
                      ),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${vp.assistantName} Productivity Assistant',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${provider.aiSettings.provider.label} · ${provider.privacyMode.label}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (widget.onOpenAiSettings != null)
                    IconButton(
                      tooltip: 'AI & Voice Preferences',
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onOpenAiSettings!();
                      },
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),

              if (vp.wakeWordEnabled) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: aura.primaryAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.hearing_rounded,
                          size: 16, color: aura.primaryAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Wake phrase active: "${vp.wakePhrase}" · Voice: ${vp.voiceChoice.label}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.send,
                decoration: InputDecoration(
                  hintText:
                      'e.g. "${vp.wakeWordEnabled ? '${vp.wakePhrase}, ' : ''}Plan my week" or "Move task..."',
                  prefixIcon: Icon(
                    Icons.bolt_rounded,
                    color: aura.primaryAccent,
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Execute productivity action',
                    onPressed: _running ? null : () => _submit(),
                    icon: _running
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(Icons.send_rounded, color: aura.primaryAccent),
                  ),
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              Text(
                'Direct Productivity Actions',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _quickActions
                    .map(
                      (cmd) => ActionChip(
                        avatar: Icon(
                          Icons.bolt_rounded,
                          size: 14,
                          color: aura.primaryAccent,
                        ),
                        label: Text(cmd, style: const TextStyle(fontSize: 12)),
                        onPressed: _running ? null : () => _submit(cmd),
                      ),
                    )
                    .toList(),
              ),

              if (last != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: (last.succeeded
                            ? aura.primaryAccent
                            : Colors.orangeAccent)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (last.succeeded
                              ? aura.primaryAccent
                              : Colors.orangeAccent)
                          .withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            last.succeeded
                                ? Icons.check_circle_rounded
                                : Icons.info_outline_rounded,
                            size: 16,
                            color: last.succeeded
                                ? aura.primaryAccent
                                : Colors.orangeAccent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              last.actionCategory ?? 'Productivity Assistant',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(color: aura.primaryAccent),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: provider.isSpeaking
                                ? 'Stop reading'
                                : 'Read aloud (${vp.voiceChoice.label})',
                            onPressed: () {
                              if (provider.isSpeaking) {
                                provider.stopSpeaking();
                              } else {
                                provider.speakText(last.summary);
                              }
                            },
                            icon: Icon(
                              provider.isSpeaking
                                  ? Icons.stop_rounded
                                  : Icons.volume_up_rounded,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        last.summary,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(height: 1.45),
                      ),
                    ],
                  ),
                ),
              ],

              // One-tap executable AI plan actions (Tasks, Focus Blocks, Reschedules, Focus Session)
              if (aiResp != null && aiResp.hasExecutableActions) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (aiResp.suggestedTasks.isNotEmpty)
                      FilledButton.icon(
                        onPressed: () async {
                          final added = await provider
                              .applyAiSuggestedTasks(aiResp.suggestedTasks);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Added $added task(s) to Tasks!'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.playlist_add_check_rounded,
                            size: 18),
                        label:
                            Text('Add ${aiResp.suggestedTasks.length} Task(s)'),
                      ),
                    if (aiResp.suggestedTimeBlocks.isNotEmpty)
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          final added = await provider
                              .applyAiTimeBlocks(aiResp.suggestedTimeBlocks);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Scheduled $added focus block(s) on Calendar!',
                                ),
                              ),
                            );
                          }
                        },
                        icon:
                            const Icon(Icons.event_available_rounded, size: 18),
                        label: Text(
                          'Schedule ${aiResp.suggestedTimeBlocks.length} Focus Block(s)',
                        ),
                      ),
                    if (aiResp.taskReschedules.isNotEmpty)
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          final moved = await provider
                              .applyAiTaskReschedules(aiResp.taskReschedules);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Rescheduled $moved low-priority task(s)!',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.low_priority_rounded, size: 18),
                        label: Text(
                          'Defer ${aiResp.taskReschedules.length} Low-Priority Task(s)',
                        ),
                      ),
                    if (aiResp.recommendedFocus != null)
                      OutlinedButton.icon(
                        onPressed: () async {
                          final rec =
                              await provider.startAiRecommendedFocusSession(
                            override: aiResp.recommendedFocus,
                          );
                          if (context.mounted) Navigator.of(context).pop();
                          widget.onJumpToFocus?.call();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Started ${rec.minutes}m ${rec.mode.label}!',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.timer_rounded, size: 18),
                        label: Text(
                          'Start ${aiResp.recommendedFocus!.minutes}m Focus',
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
