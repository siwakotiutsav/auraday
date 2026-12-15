import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Opens the quick **Koshira Productivity Assistant** command sheet from any tab.
Future<void> showProductivityAssistantSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const ProductivityAssistantSheet(),
  );
}

class ProductivityAssistantSheet extends StatefulWidget {
  const ProductivityAssistantSheet({super.key});

  @override
  State<ProductivityAssistantSheet> createState() =>
      _ProductivityAssistantSheetState();
}

class _ProductivityAssistantSheetState
    extends State<ProductivityAssistantSheet> {
  final _controller = TextEditingController();
  bool _running = false;

  static const _quickActions = [
    'Plan my day',
    'Plan my week',
    'Show overdue tasks',
    'Summarize tomorrow',
    'Generate focus blocks',
    'Protect focus time',
    'Create a study schedule',
    'Suggest priorities',
    'Remind me to submit lab grading tomorrow 9 AM',
    'Create a habit for walking 30 minutes daily',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit([String? override]) async {
    final text = (override ?? _controller.text).trim();
    if (text.isEmpty || _running) return;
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
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
      decoration: BoxDecoration(
        color: aura.cardBackground,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: aura.glassBorder),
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
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: aura.primaryAccent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Koshira Productivity Assistant',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Direct actions across Tasks, Calendar, Habits, Reminders & Focus',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.send,
              decoration: InputDecoration(
                hintText:
                    'e.g. "Create a task to submit paper Friday" or "Plan my week"',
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
              'Quick Productivity Commands',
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
                        Text(
                          last.actionCategory ?? 'Productivity Assistant',
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(color: aura.primaryAccent),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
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
          ],
        ),
      ),
    );
  }
}
