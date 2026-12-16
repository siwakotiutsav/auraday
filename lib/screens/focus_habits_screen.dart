import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/shared_widgets.dart';
import 'research_detox_screens.dart';

enum _FocusWorkspaceTab { focus, research, detox, stats }

class FocusHabitsScreen extends StatefulWidget {
  const FocusHabitsScreen({super.key});

  @override
  State<FocusHabitsScreen> createState() => _FocusHabitsScreenState();
}

class _FocusHabitsScreenState extends State<FocusHabitsScreen> {
  _FocusWorkspaceTab _tab = _FocusWorkspaceTab.focus;
  final _milestoneCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();

  @override
  void dispose() {
    _milestoneCtrl.dispose();
    _websiteCtrl.dispose();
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
                labelText: 'Active Research Project',
                hintText: 'e.g., Quantum Optics Paper',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: goalCtrl,
              decoration: const InputDecoration(
                labelText: 'Current Session Goal',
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

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Focus',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Focus Sessions · Research Mode · Detox Mode · Statistics',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<_FocusWorkspaceTab>(
                    segments: const [
                      ButtonSegment(
                        value: _FocusWorkspaceTab.focus,
                        icon: Icon(Icons.timer_rounded, size: 16),
                        label: Text('Focus Sessions'),
                      ),
                      ButtonSegment(
                        value: _FocusWorkspaceTab.research,
                        icon: Icon(Icons.science_rounded, size: 16),
                        label: Text('Research Mode'),
                      ),
                      ButtonSegment(
                        value: _FocusWorkspaceTab.detox,
                        icon: Icon(Icons.shield_rounded, size: 16),
                        label: Text('Detox Mode'),
                      ),
                      ButtonSegment(
                        value: _FocusWorkspaceTab.stats,
                        icon: Icon(Icons.bar_chart_rounded, size: 16),
                        label: Text('Statistics'),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => setState(() => _tab = s.first),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              key: ValueKey(_tab),
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 110),
              children: [
                if (_tab == _FocusWorkspaceTab.focus)
                  ..._buildFocusSessionsView(context, provider, aura)
                else if (_tab == _FocusWorkspaceTab.research)
                  ..._buildResearchModeView(context, provider, aura)
                else if (_tab == _FocusWorkspaceTab.detox)
                  ..._buildDetoxModeView(context, provider, aura)
                else
                  ..._buildStatisticsAndHistoryView(context, provider, aura),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 1. FOCUS SESSIONS TAB
  // ===========================================================================
  List<Widget> _buildFocusSessionsView(
    BuildContext context,
    AuraProvider provider,
    AuraPalette aura,
  ) {
    final fs = provider.focusSettings;
    final focusedTask = provider.focusedTask;
    final openTasks = provider.todos.where((t) => !t.isCompleted).toList();
    final aiRec = provider.aiFocusRecommendation;
    final progress = provider.focusDurationSeconds == 0
        ? 0.0
        : 1.0 - (provider.focusRemainingSeconds / provider.focusDurationSeconds);
    final now = DateTime.now();

    return [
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
        const SizedBox(height: 14),
      ],

      // Focus Hero Card (Starts Fullscreen Focus Experience)
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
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
            const SizedBox(height: 18),
            SizedBox(
              width: 184,
              height: 184,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 178,
                    height: 178,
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
                            ? 'Session Active'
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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

      const SizedBox(height: 16),

      // AI Focus Recommendation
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
                  const SizedBox(width: 8),
                  Text(
                    'AI Focus Suggestion',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${aiRec.minutes}m ${aiRec.mode.label} · ${aiRec.taskTitle}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(aiRec.reason, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () async {
                  await provider.startAiRecommendedFocusSession(
                    autoStart: true,
                  );
                  provider.openFullscreenSession(isResearch: false);
                },
                icon: const Icon(Icons.bolt_rounded, size: 18),
                label: Text('Start ${aiRec.minutes}m Recommended Session'),
              ),
            ],
          ),
        ),
      ),

      const SizedBox(height: 14),

      // Task Binding + Shield Toggles
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Session Controls & Task',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue:
                    openTasks.any((t) => t.id == provider.focusedTaskId)
                        ? provider.focusedTaskId
                        : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Focus on Task (optional)',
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
              const SizedBox(height: 6),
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
            ],
          ),
        ),
      ),

      const SizedBox(height: 20),

      // Daily Habits Section
      Row(
        children: [
          Expanded(
            child: Text(
              'Daily Habits',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          TextButton.icon(
            onPressed: () => _showAddHabitDialog(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New Habit'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (provider.habits.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No habits yet. Tap "New Habit" to build a daily streak.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        )
      else
        ...provider.habits.map((habit) {
          final doneToday = habit.isDoneOn(now);
          final streak = habit.currentStreak(now);
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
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
            ),
          );
        }),
    ];
  }

  // ===========================================================================
  // 2. RESEARCH MODE TAB (MOVED FROM HOME INTO FOCUS)
  // ===========================================================================
  List<Widget> _buildResearchModeView(
    BuildContext context,
    AuraProvider provider,
    AuraPalette aura,
  ) {
    final rm = provider.researchMode;
    final tasks = provider.researchTasks;

    return [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            colors: aura.heroGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.science_rounded,
                    color: Colors.white, size: 18),
                const SizedBox(width: 8),
                const Text(
                  'ACTIVE RESEARCH PROJECT',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () =>
                      _showEditResearchProjectDialog(context, provider),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              rm.currentProject,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 4),
            Text(
              'Goal: ${rm.currentGoal}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _HeroStatBox(
                    'Today',
                    '${provider.researchFocusMinutesToday}m',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _HeroStatBox(
                    'This Week',
                    '${provider.researchFocusMinutesThisWeek}m',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _HeroStatBox('Streak', '${rm.researchStreakDays}d'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF3B0764),
                  ),
                  onPressed: () => provider.startResearchFocusSession(
                    openFullscreen: true,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Start Research Session'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                  ),
                  onPressed: () => showCreateResearchTaskDialog(context),
                  icon: const Icon(Icons.add_task_rounded, size: 18),
                  label: const Text('Add Research Task'),
                ),
              ],
            ),
          ],
        ),
      ),

      const SizedBox(height: 16),

      // Research Milestones Card (Shown live in Fullscreen Research View too!)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Research Milestones (${rm.milestones.where((m) => m.isCompleted).length}/${rm.milestones.length})',
                style: Theme.of(context).textTheme.titleMedium,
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
              const SizedBox(height: 8),
              if (rm.milestones.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Add milestones above to track your progress during fullscreen Research sessions.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              else
                ...rm.milestones.map(
                  (m) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Checkbox(
                      value: m.isCompleted,
                      onChanged: (_) => provider.toggleResearchMilestone(m.id),
                    ),
                    title: Text(
                      m.title,
                      style: TextStyle(
                        decoration:
                            m.isCompleted ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      onPressed: () => provider.deleteResearchMilestone(m.id),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),

      const SizedBox(height: 16),

      // Research Tasks List
      Row(
        children: [
          Expanded(
            child: Text(
              'Research Tasks (${tasks.length})',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          TextButton.icon(
            onPressed: () => showCreateResearchTaskDialog(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New Task'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (tasks.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No research tasks yet. Add one above or ask Koshira Assistant to "Plan research milestones".',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        )
      else
        ...tasks.map(
          (t) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: IconButton(
                icon: Icon(
                  t.isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: aura.primaryAccent,
                ),
                onPressed: () => provider.toggleTodoCompleted(t.id),
              ),
              title: Text(t.title),
              subtitle: Text('${t.priority.label} priority'),
              trailing: FilledButton.tonalIcon(
                onPressed: () => provider.startResearchFocusSession(
                  task: t,
                  openFullscreen: true,
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: const Text('Focus'),
              ),
            ),
          ),
        ),
    ];
  }

  // ===========================================================================
  // 3. DETOX MODE TAB (MOVED FROM HOME + DEVICE APP PICKER + SOFT/HARD BLOCK)
  // ===========================================================================
  List<Widget> _buildDetoxModeView(
    BuildContext context,
    AuraProvider provider,
    AuraPalette aura,
  ) {
    final dm = provider.detoxMode;
    final isActive = dm.status == DetoxStatus.active;
    final isPaused = dm.status == DetoxStatus.paused;

    return [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            colors: dm.blockMode == DetoxBlockMode.hardBlock
                ? const [Color(0xFF1E1B4B), Color(0xFF4C1D95)]
                : aura.heroGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isActive ? Icons.verified_user_rounded : Icons.shield_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'DETOX MODE · ${dm.status.label.toUpperCase()}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    dm.blockMode.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              dm.status == DetoxStatus.inactive
                  ? '${dm.configuredMinutes}:00'
                  : dm.formattedRemaining,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Goal: ${dm.currentFocusGoal}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _HeroStatBox('Blocked Apps', '${dm.blockedApps.length}'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _HeroStatBox(
                    'Websites',
                    '${dm.blockedWebsites.length}',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _HeroStatBox(
                    'Shielded',
                    '${dm.blocksTriggeredCount}x',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isActive)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF3B0764),
                    ),
                    onPressed: provider.pauseDetoxSession,
                    icon: const Icon(Icons.pause_rounded, size: 18),
                    label: const Text('Pause Detox'),
                  )
                else if (isPaused)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF3B0764),
                    ),
                    onPressed: provider.resumeDetoxSession,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Resume Detox'),
                  )
                else
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF3B0764),
                    ),
                    onPressed: provider.startDetoxSession,
                    icon: const Icon(Icons.shield_rounded, size: 18),
                    label: const Text('Start Detox Session'),
                  ),
                if (isActive || isPaused)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                    onPressed: () => provider.stopDetoxSession(completed: false),
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('End Session'),
                  ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                  ),
                  onPressed: () => provider.triggerDetoxBlockOverlay(
                    dm.blockedApps.isNotEmpty
                        ? dm.blockedApps.first
                        : (dm.blockedWebsites.isNotEmpty
                            ? dm.blockedWebsites.first
                            : 'Distracting App'),
                  ),
                  icon: const Icon(Icons.visibility_rounded, size: 18),
                  label: const Text('Preview Block Overlay'),
                ),
              ],
            ),
          ],
        ),
      ),

      const SizedBox(height: 16),

      // Enforcement Mode Card (Soft Block vs Hard Block)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enforcement Mode',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              SegmentedButton<DetoxBlockMode>(
                segments: const [
                  ButtonSegment(
                    value: DetoxBlockMode.softBlock,
                    icon: Icon(Icons.timer_10_rounded, size: 16),
                    label: Text('Soft Block Mode'),
                  ),
                  ButtonSegment(
                    value: DetoxBlockMode.hardBlock,
                    icon: Icon(Icons.lock_rounded, size: 16),
                    label: Text('Hard Block Mode'),
                  ),
                ],
                selected: {dm.blockMode},
                onSelectionChanged: (s) =>
                    provider.updateDetoxConfig(blockMode: s.first),
              ),
              const SizedBox(height: 8),
              Text(
                dm.blockMode.subtitle,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),

      const SizedBox(height: 14),

      // Apps to Block Card (Device App List Picker)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Apps to Block (${dm.blockedApps.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      final picked = await showDeviceAppPickerSheet(
                        context,
                        initiallySelected: dm.blockedApps,
                      );
                      if (picked != null) {
                        await provider.updateDetoxConfig(blockedApps: picked);
                      }
                    },
                    icon: const Icon(Icons.apps_rounded, size: 18),
                    label: const Text('Select Device Apps'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (dm.blockedApps.isEmpty)
                Text(
                  'Tap "Select Device Apps" to pick installed applications on your device to block during Detox Mode.',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: dm.blockedApps
                      .map(
                        (app) => InputChip(
                          avatar: const Icon(Icons.block_rounded, size: 15),
                          label: Text(app),
                          onPressed: isActive
                              ? () => provider.triggerDetoxBlockOverlay(app)
                              : null,
                          onDeleted: () {
                            final next = List<String>.from(dm.blockedApps)
                              ..remove(app);
                            provider.updateDetoxConfig(blockedApps: next);
                          },
                        ),
                      )
                      .toList(),
                ),
            ],
          ),
        ),
      ),

      const SizedBox(height: 14),

      // Websites to Block Card (Manual Entry)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Websites to Block (${dm.blockedWebsites.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        showConfigureDetoxBlockListDialog(context),
                    child: const Text('Goal & Duration'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _websiteCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Enter website domain (e.g., youtube.com)',
                        isDense: true,
                      ),
                      onSubmitted: (v) async {
                        final clean = v.trim().toLowerCase();
                        if (clean.isNotEmpty &&
                            !dm.blockedWebsites.contains(clean)) {
                          await provider.updateDetoxConfig(
                            blockedWebsites: [...dm.blockedWebsites, clean],
                          );
                          _websiteCtrl.clear();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () async {
                      final clean = _websiteCtrl.text.trim().toLowerCase();
                      if (clean.isNotEmpty &&
                          !dm.blockedWebsites.contains(clean)) {
                        await provider.updateDetoxConfig(
                          blockedWebsites: [...dm.blockedWebsites, clean],
                        );
                        _websiteCtrl.clear();
                      }
                    },
                    child: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (dm.blockedWebsites.isEmpty)
                Text(
                  'Add distracting websites manually above (e.g., reddit.com, youtube.com, x.com).',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: dm.blockedWebsites
                      .map(
                        (site) => InputChip(
                          avatar: const Icon(Icons.public_off_rounded, size: 15),
                          label: Text(site),
                          onPressed: isActive
                              ? () => provider.triggerDetoxBlockOverlay(site)
                              : null,
                          onDeleted: () {
                            final next = List<String>.from(dm.blockedWebsites)
                              ..remove(site);
                            provider.updateDetoxConfig(blockedWebsites: next);
                          },
                        ),
                      )
                      .toList(),
                ),
            ],
          ),
        ),
      ),
    ];
  }

  // ===========================================================================
  // 4. STATISTICS, FOCUS HISTORY & RESEARCH HISTORY TAB
  // ===========================================================================
  List<Widget> _buildStatisticsAndHistoryView(
    BuildContext context,
    AuraProvider provider,
    AuraPalette aura,
  ) {
    final rm = provider.researchMode;
    final dm = provider.detoxMode;

    return [
      Row(
        children: [
          Expanded(
            child: _StatCard(
              icon: Icons.timer_rounded,
              label: 'Focus Today',
              value: '${provider.focusMinutesToday}m',
              subtitle: '${provider.completedFocusSessionsToday} sessions',
              color: aura.primaryAccent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatCard(
              icon: Icons.science_rounded,
              label: 'Research Week',
              value: '${provider.researchFocusMinutesThisWeek}m',
              subtitle: '${rm.researchStreakDays}d streak',
              color: aura.secondaryAccent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatCard(
              icon: Icons.shield_rounded,
              label: 'Detox Total',
              value: '${dm.totalDetoxMinutes}m',
              subtitle: '${dm.totalCompletedSessions} sessions',
              color: aura.googleBadge,
            ),
          ),
        ],
      ),
      const SizedBox(height: 22),

      // Focus History
      Text(
        'Focus History',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      if (provider.focusHistory.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No completed Focus sessions yet. Complete a Focus block to log your history here.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        )
      else
        ...provider.focusHistory.take(10).map(
              (rec) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.timer_rounded, color: aura.primaryAccent),
                  title: Text(rec.taskTitle ?? rec.mode.label),
                  subtitle: Text(
                    '${rec.durationMinutes} min · ${rec.mode.label} · ${DateFormat('MMM d, h:mm a').format(rec.completedAt)}',
                  ),
                ),
              ),
            ),

      const SizedBox(height: 20),

      // Research History
      Text(
        'Research History',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      if (rm.history.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No completed Research sessions yet. Start a session in Research Mode to log your research progress.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        )
      else
        ...rm.history.take(10).map(
              (rec) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading:
                      Icon(Icons.science_rounded, color: aura.secondaryAccent),
                  title: Text(rec.projectName),
                  subtitle: Text(
                    '${rec.durationMinutes} min · Goal: ${rec.goal} · ${DateFormat('MMM d, h:mm a').format(rec.completedAt)}',
                  ),
                ),
              ),
            ),

      const SizedBox(height: 20),

      // Detox History
      Text(
        'Detox History',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      if (dm.history.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No completed Detox sessions yet.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        )
      else
        ...dm.history.take(10).map(
              (rec) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.shield_rounded, color: aura.googleBadge),
                  title: Text(rec.focusGoal),
                  subtitle: Text(
                    '${rec.durationMinutes} min · ${rec.blockedAppsCount} apps · ${rec.blockedWebsitesCount} sites · ${DateFormat('MMM d, h:mm a').format(rec.completedAt)}',
                  ),
                ),
              ),
            ),
    ];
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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

class _HeroStatBox extends StatelessWidget {
  final String label;
  final String value;

  const _HeroStatBox(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color color;

  const _StatCard({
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
