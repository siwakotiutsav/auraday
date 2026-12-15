import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/shared_widgets.dart';

class FocusHabitsScreen extends StatelessWidget {
  const FocusHabitsScreen({super.key});

  String _formatSeconds(int total) {
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _showAddHabitDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Daily Habit'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g., Read 15 pages, Meditate 10m',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Add Habit'),
          ),
        ],
      ),
    );
    if (created != null && created.isNotEmpty && context.mounted) {
      await context.read<AuraProvider>().addHabit(created, 'bolt');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final fs = provider.focusSettings;
    final focusedTask = provider.focusedTask;
    final openTasks = provider.todos.where((t) => !t.isCompleted).toList();
    final aiRec = provider.aiFocusRecommendation;
    final progress = provider.focusDurationSeconds == 0
        ? 0.0
        : 1.0 - (provider.focusRemainingSeconds / provider.focusDurationSeconds);
    final now = DateTime.now();

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
        children: [
          Text(
            'Focus & Habits',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),

          // Break Reminder Banner (triggers automatically when a focus block finishes)
          if (provider.breakReminderPending) ...[
            Card(
              color: aura.googleBadge.withValues(alpha: 0.16),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.coffee_rounded, color: aura.googleBadge),
                        const SizedBox(width: 8),
                        Text(
                          'Break Reminder',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(provider.breakReminderMessage),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () {
                            provider.dismissBreakReminder();
                            provider.toggleFocusTimer();
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Start Break Timer'),
                        ),
                        TextButton(
                          onPressed: provider.dismissBreakReminder,
                          child: const Text('Dismiss'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // AI-Assisted Focus Mode Hero Card (Pomodoro + Deep Work Blocks)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(
                colors: aura.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              children: [
                // Mode Switcher: Pomodoro vs Deep Work
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _PhaseChip(
                      label: 'Pomodoro (25m)',
                      selected: fs.mode == FocusModeType.pomodoro,
                      onTap: () => provider.setFocusMode(FocusModeType.pomodoro),
                    ),
                    _PhaseChip(
                      label: 'Deep Work (50m)',
                      selected: fs.mode == FocusModeType.deepWork &&
                          fs.deepWorkMinutes == 50,
                      onTap: () => provider.setFocusMode(
                        FocusModeType.deepWork,
                        deepWorkMinutes: 50,
                      ),
                    ),
                    _PhaseChip(
                      label: 'Deep Work (90m)',
                      selected: fs.mode == FocusModeType.deepWork &&
                          fs.deepWorkMinutes == 90,
                      onTap: () => provider.setFocusMode(
                        FocusModeType.deepWork,
                        deepWorkMinutes: 90,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _PhaseChip(
                      label: 'Focus ${fs.focusMinutes}m',
                      selected: provider.focusPhase == FocusPhase.focus,
                      onTap: () => provider.setFocusPhase(FocusPhase.focus),
                    ),
                    _PhaseChip(
                      label: 'Short Break ${fs.shortBreakMinutes}m',
                      selected: provider.focusPhase == FocusPhase.shortBreak,
                      onTap: () =>
                          provider.setFocusPhase(FocusPhase.shortBreak),
                    ),
                    _PhaseChip(
                      label: 'Long Break ${fs.longBreakMinutes}m',
                      selected: provider.focusPhase == FocusPhase.longBreak,
                      onTap: () => provider.setFocusPhase(FocusPhase.longBreak),
                    ),
                  ],
                ),
                if (provider.isSuppressingNotifications) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.notifications_off_rounded,
                          color: Color(0xFFFBBF24),
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Focus Shield Active · ${provider.suppressedNotificationsDuringFocus.length} held',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: 190,
                  height: 190,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 186,
                        height: 186,
                        child: CircularProgressIndicator(
                          value: progress.clamp(0.0, 1.0),
                          strokeWidth: 10,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          valueColor: const AlwaysStoppedAnimation(Colors.white),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatSeconds(provider.focusRemainingSeconds),
                            style: Theme.of(context)
                                .textTheme
                                .displaySmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          Text(
                            provider.isFocusRunning
                                ? (fs.mode == FocusModeType.deepWork
                                    ? 'Deep Work Flow'
                                    : 'In Focus Flow')
                                : fs.mode.label,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (focusedTask != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.task_alt_rounded,
                            color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            focusedTask.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.check_circle_rounded,
                              color: Color(0xFF34D399), size: 20),
                          tooltip: 'Complete task in Focus Mode',
                          onPressed: provider.completeFocusedTaskInSession,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF3B0764),
                      ),
                      onPressed: provider.toggleFocusTimer,
                      icon: Icon(
                        provider.isFocusRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(provider.isFocusRunning ? 'Pause' : 'Start Focus'),
                    ),
                    if (provider.isFocusRunning)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                        onPressed: provider.completeCurrentFocusBlock,
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Finish Block'),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: provider.resetFocusTimer,
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: const Text('Reset'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // AI Focus Coach Recommendation Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded,
                          size: 18, color: aura.primaryAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'AI-Assisted Focus Recommendation',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${aiRec.mode.label} (${aiRec.minutes}m) · ${aiRec.taskTitle}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    aiRec.reason,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: () => provider.startAiRecommendedFocusSession(),
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: Text(
                      'Launch ${aiRec.minutes}m ${aiRec.mode.label}',
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Focus Mode Controls: Notification Suppression, Break Reminders & Task Tracker
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Focus Mode Protection & Tracking',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: fs.suppressNotifications,
                    onChanged: (v) => provider.updateFocusSettings(
                      fs.copyWith(suppressNotifications: v),
                    ),
                    title: const Text('Suppress Notifications During Focus'),
                    subtitle: const Text(
                      'Holds non-urgent reminders until your focus block finishes.',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: fs.enableBreakReminders,
                    onChanged: (v) => provider.updateFocusSettings(
                      fs.copyWith(enableBreakReminders: v),
                    ),
                    title: const Text('Break Reminders'),
                    subtitle: const Text(
                      'Prompts a stretch & hydration break when each block ends.',
                    ),
                  ),
                  if (openTasks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: openTasks.any((t) => t.id == provider.focusedTaskId)
                          ? provider.focusedTaskId
                          : '',
                      decoration: const InputDecoration(
                        labelText: 'Track Task Completion in Focus Mode',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text(
                            'No task linked (General Focus)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ...openTasks.take(12).map(
                              (t) => DropdownMenuItem(
                                value: t.id,
                                child: Text(
                                  '${t.title} [${t.priority.label}]',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                      ],
                      onChanged: (id) {
                        if (id == null || id.isEmpty) {
                          provider.bindTaskToFocus(null);
                        } else {
                          final match = openTasks.firstWhere((t) => t.id == id);
                          provider.bindTaskToFocus(match);
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Productivity Stats Row
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Icon(Icons.bolt_rounded, color: aura.primaryAccent),
                        const SizedBox(height: 4),
                        Text(
                          '${provider.completedFocusSessionsToday}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Text('Sessions', style: TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Icon(Icons.schedule_rounded, color: aura.secondaryAccent),
                        const SizedBox(height: 4),
                        Text(
                          '${provider.focusMinutesToday}m',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Text('Focus Time', style: TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Icon(Icons.check_circle_rounded,
                            color: aura.googleBadge),
                        const SizedBox(height: 4),
                        Text(
                          '${provider.focusTasksCompletedToday}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Text('Focus Done', style: TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Icon(Icons.local_fire_department_rounded,
                            color: aura.warmHighlight),
                        const SizedBox(height: 4),
                        Text(
                          '${provider.topHabitStreak}d',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Text('Streak', style: TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: Text(
                  'Habit Streaks (7-Day Pulse)',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _showAddHabitDialog(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Habit'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (provider.habits.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 40,
                      color: aura.primaryAccent.withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No habits yet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Create your own daily habits and track 7-day streaks at your own pace.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => _showAddHabitDialog(context),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Create First Habit'),
                    ),
                  ],
                ),
              ),
            )
          else
            ...provider.habits.map((habit) {
            final doneToday = habit.isDoneOn(now);
            final streak = habit.currentStreak(now);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor:
                              aura.primaryAccent.withValues(alpha: 0.16),
                          foregroundColor: aura.primaryAccent,
                          child: Icon(iconFromName(habit.iconName), size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                habit.title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                habit.isPaused
                                    ? 'Paused · 🔥 $streak day streak'
                                    : '🔥 $streak day streak',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: habit.isPaused ? 'Resume habit' : 'Pause habit',
                          icon: Icon(
                            habit.isPaused
                                ? Icons.play_circle_outline_rounded
                                : Icons.pause_circle_outline_rounded,
                            size: 20,
                          ),
                          onPressed: () => provider.setHabitPaused(
                            habit.id,
                            !habit.isPaused,
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: habit.isPaused
                              ? null
                              : () => provider.toggleHabitToday(habit.id),
                          child: Text(doneToday ? 'Done ✓' : 'Check In'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 18),
                          onPressed: () => provider.deleteHabit(habit.id),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(7, (idx) {
                        final day = now.subtract(Duration(days: 6 - idx));
                        final done = habit.isDoneOn(day);
                        return Column(
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: done
                                    ? aura.primaryAccent
                                    : aura.primaryAccent
                                        .withValues(alpha: 0.12),
                              ),
                              child: done
                                  ? const Icon(Icons.check_rounded,
                                      size: 15, color: Colors.white)
                                  : null,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                                  [day.weekday - 1],
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        );
                      }),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _PhaseChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PhaseChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFF3B0764) : Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
