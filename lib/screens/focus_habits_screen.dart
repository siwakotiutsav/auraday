import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/shared_widgets.dart';
import 'research_detox_screens.dart';

/// Main Productivity Center of Koshira — a single, clean scrolling dashboard
/// with zero internal sub-tabs or segmented selectors:
/// Focus Sessions → Research Mode → Detox Mode → Statistics → History.
class FocusHabitsScreen extends StatefulWidget {
  const FocusHabitsScreen({super.key});

  @override
  State<FocusHabitsScreen> createState() => _FocusHabitsScreenState();
}

class _FocusHabitsScreenState extends State<FocusHabitsScreen> {
  final _milestoneCtrl = TextEditingController();

  @override
  void dispose() {
    _milestoneCtrl.dispose();
    super.dispose();
  }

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

  Future<void> _showEditResearchProjectDialog(
    BuildContext context,
    AuraProvider provider,
  ) async {
    final rm = provider.researchMode;
    final projCtrl = TextEditingController(
      text: rm.currentProject == 'Not set' ? '' : rm.currentProject,
    );
    final goalCtrl = TextEditingController(text: rm.currentGoal);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Research Project & Goal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: projCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Current Project',
                hintText: 'e.g., Quantum Optics Paper',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: goalCtrl,
              decoration: const InputDecoration(
                labelText: 'Session Goal',
                hintText: 'e.g., Complete literature synthesis section',
              ),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true && context.mounted) {
      await provider.setResearchProject(projCtrl.text);
      await provider.setResearchGoal(goalCtrl.text);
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
    final rm = provider.researchMode;
    final dm = provider.detoxMode;
    final researchTasks = provider.researchTasks;
    final progress = provider.focusDurationSeconds == 0
        ? 0.0
        : (1.0 - (provider.focusRemainingSeconds / provider.focusDurationSeconds))
            .clamp(0.0, 1.0);
    final now = DateTime.now();

    final activeFocusDisplay = provider.isFocusRunning
        ? _formatSeconds(provider.focusRemainingSeconds)
        : 'Idle';
    final detoxActive = dm.status == DetoxStatus.active;
    final detoxPaused = dm.status == DetoxStatus.paused;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
        children: [
          // Page Header (matches Tasks, Habits & Settings hierarchy)
          Text(
            'Focus',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Focus, Research, Detox, and progress in one clean dashboard',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 20),

          // ===================================================================
          // 1. FOCUS SESSIONS
          // ===================================================================
          _FocusSectionHeader(
            icon: Icons.timer_rounded,
            title: 'Focus Sessions',
            subtitle: focusedTask != null
                ? 'Active task: ${focusedTask.title}'
                : fs.mode.subtitle,
            color: aura.primaryAccent,
          ),
          const SizedBox(height: 12),

          if (provider.breakReminderPending) ...[
            Card(
              color: aura.googleBadge.withValues(alpha: 0.14),
              child: Padding(
                padding: const EdgeInsets.all(16),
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
                          label: const Text('Start Break'),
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

          // Primary Focus Session Hero Card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: aura.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _DurationChip(
                      label: 'Pomodoro 25m',
                      selected: fs.mode == FocusModeType.pomodoro,
                      onTap: () => provider.setFocusMode(FocusModeType.pomodoro),
                    ),
                    _DurationChip(
                      label: 'Deep Work 50m',
                      selected: fs.mode == FocusModeType.deepWork &&
                          fs.deepWorkMinutes == 50,
                      onTap: () => provider.setFocusMode(
                        FocusModeType.deepWork,
                        deepWorkMinutes: 50,
                      ),
                    ),
                    _DurationChip(
                      label: 'Deep Work 90m',
                      selected: fs.mode == FocusModeType.deepWork &&
                          fs.deepWorkMinutes == 90,
                      onTap: () => provider.setFocusMode(
                        FocusModeType.deepWork,
                        deepWorkMinutes: 90,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: 176,
                  height: 176,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 170,
                        height: 170,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 9,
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
                          const SizedBox(height: 2),
                          Text(
                            provider.isFocusRunning
                                ? 'In Focus Flow'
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
                const SizedBox(height: 18),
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
                      onPressed: () {
                        if (provider.isFocusRunning) {
                          provider.openFullscreenSession(isResearch: false);
                        } else {
                          provider.startFullscreenFocusSession();
                        }
                      },
                      icon: Icon(
                        provider.isFocusRunning
                            ? Icons.open_in_full_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(
                        provider.isFocusRunning
                            ? 'Enter Fullscreen'
                            : 'Start Focus Session',
                      ),
                    ),
                    if (provider.isFocusRunning)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                        onPressed: provider.toggleFocusTimer,
                        icon: const Icon(Icons.pause_rounded, size: 18),
                        label: const Text('Pause'),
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

          const SizedBox(height: 12),

          // Task Binding, Focus Shield & AI Coach Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String?>(
                    initialValue:
                        openTasks.any((t) => t.id == provider.focusedTaskId)
                            ? provider.focusedTaskId
                            : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Focus Task (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('General Focus Session'),
                      ),
                      ...openTasks.map(
                        (t) => DropdownMenuItem<String?>(
                          value: t.id,
                          child: Text(t.title, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (id) {
                      final match = id == null
                          ? null
                          : openTasks.firstWhere((t) => t.id == id);
                      provider.bindTaskToFocus(match);
                    },
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: fs.suppressNotifications,
                    onChanged: (v) => provider.updateFocusSettings(
                      fs.copyWith(suppressNotifications: v),
                    ),
                    title: const Text('Suppress Notifications During Focus'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: fs.enableBreakReminders,
                    onChanged: (v) => provider.updateFocusSettings(
                      fs.copyWith(enableBreakReminders: v),
                    ),
                    title: const Text('Break Reminders'),
                  ),
                  const Divider(height: 18),
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded,
                          size: 16, color: aura.primaryAccent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Recommended: ${aiRec.minutes}m ${aiRec.mode.label} · ${aiRec.taskTitle}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await provider.startAiRecommendedFocusSession(
                            autoStart: true,
                          );
                          provider.openFullscreenSession(isResearch: false);
                        },
                        child: const Text('Start'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1),
          ),

          // ===================================================================
          // 2. RESEARCH MODE (Underneath Focus Sessions)
          // ===================================================================
          _FocusSectionHeader(
            icon: Icons.science_rounded,
            title: 'Research Mode',
            subtitle: 'Deep academic & project work',
            color: aura.secondaryAccent,
            trailingLabel: 'Edit Project',
            onTrailingTap: () =>
                _showEditResearchProjectDialog(context, provider),
          ),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.folder_special_rounded,
                        size: 20,
                        color: aura.primaryAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Current Project',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            Text(
                              rm.currentProject,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      _PillBadge(
                        label: 'Streak: ${rm.researchStreakDays} d',
                        color: aura.primaryAccent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _DashboardMetricTile(
                          label: 'Current Focus Session',
                          value: activeFocusDisplay,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DashboardMetricTile(
                          label: "Today's Research Time",
                          value: '${provider.researchFocusMinutesToday} min',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _DashboardMetricTile(
                          label: 'Weekly Research Time',
                          value: '${provider.researchFocusMinutesThisWeek} min',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DashboardMetricTile(
                          label: 'Research Tasks Remaining',
                          value: '${researchTasks.length} remaining',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => provider.startResearchFocusSession(
                          openFullscreen: true,
                        ),
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Start Research Session'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            provider.continuePreviousResearchSession(),
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: const Text('Resume Session'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => showCreateResearchTaskDialog(context),
                        icon: const Icon(Icons.add_task_rounded, size: 18),
                        label: const Text('Create Research Task'),
                      ),
                    ],
                  ),

                  const Divider(height: 24),

                  // Inline Milestones & Tasks inside Research Mode card
                  Text(
                    'Milestones (${rm.milestones.where((m) => m.isCompleted).length}/${rm.milestones.length})',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _milestoneCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Add milestone (e.g., Literature Review)',
                            isDense: true,
                          ),
                          onSubmitted: (v) async {
                            if (v.trim().isNotEmpty) {
                              await provider.addResearchMilestone(v);
                              _milestoneCtrl.clear();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: () async {
                          if (_milestoneCtrl.text.trim().isNotEmpty) {
                            await provider
                                .addResearchMilestone(_milestoneCtrl.text);
                            _milestoneCtrl.clear();
                          }
                        },
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                  if (rm.milestones.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    ...rm.milestones.map(
                      (m) => CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: m.isCompleted,
                        title: Text(
                          m.title,
                          style: TextStyle(
                            decoration: m.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        secondary: IconButton(
                          icon: const Icon(Icons.close_rounded, size: 16),
                          onPressed: () =>
                              provider.deleteResearchMilestone(m.id),
                        ),
                        onChanged: (_) =>
                            provider.toggleResearchMilestone(m.id),
                      ),
                    ),
                  ],
                  if (researchTasks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Active Research Tasks',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    ...researchTasks.take(4).map(
                          (t) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                t.isCompleted
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: aura.primaryAccent,
                                size: 20,
                              ),
                              onPressed: () =>
                                  provider.toggleTodoCompleted(t.id),
                            ),
                            title: Text(t.title),
                            trailing: TextButton(
                              onPressed: () =>
                                  provider.startResearchFocusSession(
                                task: t,
                                openFullscreen: true,
                              ),
                              child: const Text('Focus'),
                            ),
                          ),
                        ),
                  ],
                ],
              ),
            ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1),
          ),

          // ===================================================================
          // 3. DETOX MODE (Below Research Mode)
          // ===================================================================
          _FocusSectionHeader(
            icon: Icons.shield_rounded,
            title: 'Detox Mode',
            subtitle: '${dm.blockMode.label} · Anti-distraction protection',
            color: aura.googleBadge,
            trailingLabel: 'Preview Overlay',
            onTrailingTap: () => provider.triggerDetoxBlockOverlay(
              dm.blockedApps.isNotEmpty
                  ? dm.blockedApps.first
                  : (dm.blockedWebsites.isNotEmpty
                      ? dm.blockedWebsites.first
                      : 'Distracting App'),
            ),
          ),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        detoxActive
                            ? Icons.verified_user_rounded
                            : Icons.shield_outlined,
                        size: 20,
                        color: detoxActive
                            ? aura.googleBadge
                            : aura.primaryAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Active Goal',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            Text(
                              dm.currentFocusGoal,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      _PillBadge(
                        label: dm.status.label,
                        color: detoxActive
                            ? aura.googleBadge
                            : aura.primaryAccent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _DashboardMetricTile(
                          label: 'Detox Status',
                          value: '${dm.status.label} (${dm.blockMode.label})',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DashboardMetricTile(
                          label: 'Active Block Timer',
                          value: dm.status == DetoxStatus.inactive
                              ? '${dm.configuredMinutes}:00'
                              : dm.formattedRemaining,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _DashboardMetricTile(
                          label: 'Blocked Applications',
                          value: '${dm.blockedApps.length}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DashboardMetricTile(
                          label: 'Blocked Websites',
                          value: '${dm.blockedWebsites.length}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (detoxActive)
                        FilledButton.icon(
                          onPressed: provider.pauseDetoxSession,
                          icon: const Icon(Icons.pause_rounded, size: 18),
                          label: const Text('Pause Detox'),
                        )
                      else
                        FilledButton.icon(
                          onPressed: provider.startDetoxSession,
                          icon: const Icon(Icons.shield_rounded, size: 18),
                          label: const Text('Start Detox Session'),
                        ),
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            showConfigureDetoxBlockListDialog(context),
                        icon: const Icon(Icons.tune_rounded, size: 18),
                        label: const Text('Configure Blocking'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          if (detoxPaused) {
                            provider.resumeDetoxSession();
                          } else if (!detoxActive) {
                            provider.startDetoxSession();
                          }
                        },
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Resume Session'),
                      ),
                      if (detoxActive || detoxPaused)
                        TextButton.icon(
                          onPressed: () =>
                              provider.stopDetoxSession(completed: false),
                          icon: const Icon(Icons.stop_rounded, size: 18),
                          label: const Text('End'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1),
          ),

          // ===================================================================
          // 4. STATISTICS (+ Daily Habits)
          // ===================================================================
          _FocusSectionHeader(
            icon: Icons.bar_chart_rounded,
            title: 'Statistics',
            subtitle: 'Daily focus, research & detox progress',
            color: aura.primaryAccent,
            trailingLabel: 'New Habit',
            onTrailingTap: () => _showAddHabitDialog(context),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _StatSummaryCard(
                  icon: Icons.timer_rounded,
                  label: 'Focus Today',
                  value: '${provider.focusMinutesToday}m',
                  subtitle: '${provider.completedFocusSessionsToday} sessions',
                  color: aura.primaryAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatSummaryCard(
                  icon: Icons.science_rounded,
                  label: 'Research Week',
                  value: '${provider.researchFocusMinutesThisWeek}m',
                  subtitle: '${rm.researchStreakDays}d streak',
                  color: aura.secondaryAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatSummaryCard(
                  icon: Icons.shield_rounded,
                  label: 'Detox Total',
                  value: '${dm.totalDetoxMinutes}m',
                  subtitle: '${dm.totalCompletedSessions} sessions',
                  color: aura.googleBadge,
                ),
              ),
            ],
          ),

          if (provider.habits.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: provider.habits.map((habit) {
                  final doneToday = habit.isDoneOn(now);
                  final streak = habit.currentStreak(now);
                  return ListTile(
                    leading: Icon(
                      iconFromName(habit.iconName),
                      color: doneToday ? aura.primaryAccent : null,
                    ),
                    title: Text(habit.title),
                    subtitle: Text('Streak: $streak days'),
                    trailing: Checkbox(
                      value: doneToday,
                      onChanged: (_) => provider.toggleHabitToday(habit.id),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1),
          ),

          // ===================================================================
          // 5. HISTORY (Focus · Research · Detox)
          // ===================================================================
          _FocusSectionHeader(
            icon: Icons.history_rounded,
            title: 'History',
            subtitle: 'Recent Focus, Research & Detox sessions',
            color: aura.secondaryAccent,
          ),
          const SizedBox(height: 12),

          if (provider.focusHistory.isEmpty &&
              rm.history.isEmpty &&
              dm.history.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  'Your completed Focus, Research, and Detox sessions will appear here.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            )
          else ...[
            ...provider.focusHistory.take(6).map(
                  (rec) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading:
                          Icon(Icons.timer_rounded, color: aura.primaryAccent),
                      title: Text(rec.taskTitle ?? rec.mode.label),
                      subtitle: Text(
                        'Focus · ${rec.durationMinutes} min · ${DateFormat('MMM d, h:mm a').format(rec.completedAt)}',
                      ),
                    ),
                  ),
                ),
            ...rm.history.take(6).map(
                  (rec) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(Icons.science_rounded,
                          color: aura.secondaryAccent),
                      title: Text(rec.projectName),
                      subtitle: Text(
                        'Research · ${rec.durationMinutes} min · ${DateFormat('MMM d, h:mm a').format(rec.completedAt)}',
                      ),
                    ),
                  ),
                ),
            ...dm.history.take(6).map(
                  (rec) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading:
                          Icon(Icons.shield_rounded, color: aura.googleBadge),
                      title: Text(rec.focusGoal),
                      subtitle: Text(
                        'Detox · ${rec.durationMinutes} min · ${rec.blockedAppsCount} apps · ${DateFormat('MMM d, h:mm a').format(rec.completedAt)}',
                      ),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class _FocusSectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String? trailingLabel;
  final VoidCallback? onTrailingTap;

  const _FocusSectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    this.trailingLabel,
    this.onTrailingTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        if (trailingLabel != null && onTrailingTap != null)
          TextButton(
            onPressed: onTrailingTap,
            child: Text(trailingLabel!),
          ),
      ],
    );
  }
}

class _DurationChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DurationChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFF3B0764) : Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _DashboardMetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _DashboardMetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: aura.primaryAccent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: aura.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _PillBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _StatSummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color color;

  const _StatSummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
