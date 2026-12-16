import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  ReminderType? _filter;

  Future<void> _showAddReminderDialog() async {
    final titleCtrl = TextEditingController();
    ReminderType type = ReminderType.task;
    DateTime when = DateTime.now().add(const Duration(hours: 1));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('New Smart Reminder'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Reminder Title'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<ReminderType>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Reminder Type'),
                items: ReminderType.values
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => type = v);
                },
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final t = await showTimePicker(
                    context: ctx,
                    initialTime: TimeOfDay.fromDateTime(when),
                  );
                  if (t != null) {
                    setState(() {
                      when = DateTime(
                        when.year,
                        when.month,
                        when.day,
                        t.hour,
                        t.minute,
                      );
                    });
                  }
                },
                icon: const Icon(Icons.schedule_rounded),
                label: Text(DateFormat('MMM d · h:mm a').format(when)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Schedule'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty && mounted) {
      await context.read<AuraProvider>().addCustomReminder(
            title: titleCtrl.text,
            type: type,
            scheduledAt: when,
          );
    }
  }

  IconData _typeIcon(ReminderType t) => switch (t) {
        ReminderType.task => Icons.task_alt_rounded,
        ReminderType.meeting => Icons.groups_rounded,
        ReminderType.habit => Icons.local_fire_department_rounded,
        ReminderType.focusSessionStart => Icons.timer_rounded,
        ReminderType.morningBriefing => Icons.wb_sunny_rounded,
        ReminderType.dailyPlanning => Icons.event_note_rounded,
      };

  Future<void> _rescheduleReminder(ReminderItem rem) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: rem.scheduledAt,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(rem.scheduledAt),
    );
    if (pickedTime == null || !mounted) return;
    final nextTime = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    await context.read<AuraProvider>().rescheduleReminder(rem.id, nextTime);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final quiet = provider.quietHours;
    final list = provider.activeReminders.where((r) {
      if (_filter == null) return true;
      return r.type == _filter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reminders & Notification Center'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_alert_rounded),
            tooltip: 'New Reminder',
            onPressed: _showAddReminderDialog,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Quiet Hours & Smart Scheduling Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: quiet.enabled,
                    onChanged: (v) =>
                        provider.updateQuietHours(quiet.copyWith(enabled: v)),
                    title: const Text('Quiet Hours & Smart Scheduling'),
                    subtitle: Text(
                      '${quiet.startHour.toString().padLeft(2, '0')}:00 – '
                      '${quiet.endHour.toString().padLeft(2, '0')}:00 · Defers non-urgent reminders until morning',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: quiet.allowMorningBriefing,
                    onChanged: (v) => provider.updateQuietHours(
                      quiet.copyWith(allowMorningBriefing: v),
                    ),
                    title: const Text('Allow Morning Briefing during Quiet Hours'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('All (${provider.activeReminders.length})'),
                  selected: _filter == null,
                  onSelected: (_) => setState(() => _filter = null),
                ),
                const SizedBox(width: 8),
                ...ReminderType.values.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(t.label),
                      selected: _filter == t,
                      onSelected: (_) => setState(() => _filter = t),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('No active reminders in this view.')),
              ),
            )
          else
            ...list.map(
              (rem) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(_typeIcon(rem.type),
                              size: 18, color: aura.primaryAccent),
                          const SizedBox(width: 8),
                          Text(
                            rem.type.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: aura.primaryAccent,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            DateFormat('EEE, MMM d · h:mm a')
                                .format(rem.scheduledAt),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Read reminder aloud',
                            icon: const Icon(Icons.volume_up_rounded, size: 18),
                            onPressed: () => provider.speakReminder(rem),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        rem.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (rem.body.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(rem.body,
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => provider.completeReminder(rem.id),
                            icon: const Icon(Icons.check_rounded, size: 16),
                            label: const Text('Mark Complete'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => provider.snoozeReminder(
                              rem.id,
                              const Duration(minutes: 15),
                            ),
                            icon: const Icon(Icons.snooze_rounded, size: 16),
                            label: const Text('Snooze 15m'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _rescheduleReminder(rem),
                            icon: const Icon(Icons.schedule_rounded, size: 16),
                            label: const Text('Reschedule'),
                          ),
                          TextButton(
                            onPressed: () => provider.dismissReminder(rem.id),
                            child: const Text('Dismiss'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
