import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/shared_widgets.dart';

class _GoalPreset {
  final String category;
  final String title;
  final TaskPriority priority;
  final int daysOut;
  final RecurrenceConfig recurrence;
  final List<String> subtasks;

  const _GoalPreset({
    required this.category,
    required this.title,
    required this.priority,
    required this.daysOut,
    this.recurrence = const RecurrenceConfig(),
    required this.subtasks,
  });
}

class TodoWizardScreen extends StatefulWidget {
  const TodoWizardScreen({super.key});

  @override
  State<TodoWizardScreen> createState() => _TodoWizardScreenState();
}

class _TodoWizardScreenState extends State<TodoWizardScreen> {
  static const _categories = [
    ('personal', 'Personal', Icons.home_rounded),
    ('work', 'Work', Icons.work_rounded),
    ('school', 'School / University', Icons.school_rounded),
    ('health', 'Habit', Icons.repeat_rounded),
    ('project', 'Project Group', Icons.rocket_launch_rounded),
  ];

  static const _presets = [
    _GoalPreset(
      category: 'school',
      title: 'Finish research paper',
      priority: TaskPriority.urgent,
      daysOut: 5,
      subtasks: [
        'Finalize thesis statement & outline',
        'Collect 6 peer-reviewed sources & citations',
        'Write first draft of intro & body sections',
        'Revise, proofread & format bibliography',
        'Submit final PDF before deadline',
      ],
    ),
    _GoalPreset(
      category: 'personal',
      title: 'Plan vacation',
      priority: TaskPriority.medium,
      daysOut: 14,
      subtasks: [
        'Pick destination, travel dates & budget',
        'Book flights and hotel / lodging',
        'Check weather forecast & build packing list',
        'Add itinerary & flight times to Calendar',
      ],
    ),
    _GoalPreset(
      category: 'school',
      title: 'Study for exam',
      priority: TaskPriority.high,
      daysOut: 4,
      recurrence: RecurrenceConfig(
        frequency: RecurrenceFrequency.daily,
        endAfterOccurrences: 4,
      ),
      subtasks: [
        'Review lecture notes & highlight weak topics',
        'Complete 2 Pomodoro active-recall sprints',
        'Take timed practice quiz',
        'Light recap night before exam',
      ],
    ),
    _GoalPreset(
      category: 'project',
      title: 'Organize project',
      priority: TaskPriority.high,
      daysOut: 7,
      subtasks: [
        'Define milestone scope & success metrics',
        'Break deliverables into owner subtasks',
        'Schedule kickoff & review on Outlook/Google',
        'Ship v1 milestone & retrospective',
      ],
    ),
  ];

  int _step = 0;
  String _category = 'personal';
  final _goalCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _newStepCtrl = TextEditingController();

  TaskPriority _priority = TaskPriority.high;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 2));
  bool _enableReminder = true;
  bool _addCalendarBlock = true;
  bool _inMyDay = true;
  bool _isImportant = true;
  RecurrenceConfig _recurrence = const RecurrenceConfig();
  final List<String> _steps = [];

  @override
  void initState() {
    super.initState();
    _applyPreset(_presets.first);
  }

  void _applyPreset(_GoalPreset preset) {
    _category = preset.category;
    _goalCtrl.text = preset.title;
    _priority = preset.priority;
    _dueDate = DateTime.now().add(Duration(days: preset.daysOut));
    _recurrence = preset.recurrence;
    _steps
      ..clear()
      ..addAll(preset.subtasks);
  }

  void _autoGenerateFromCustomGoal(String goal) {
    final g = goal.trim();
    if (g.isEmpty) return;
    final lower = g.toLowerCase();
    for (final p in _presets) {
      if (lower.contains(p.title.toLowerCase().split(' ').last)) {
        setState(() {
          _priority = p.priority;
          _dueDate = DateTime.now().add(Duration(days: p.daysOut));
          _recurrence = p.recurrence;
          _steps
            ..clear()
            ..addAll(p.subtasks);
        });
        return;
      }
    }
    setState(() {
      _steps
        ..clear()
        ..addAll([
          'Clarify scope & key requirements for "$g"',
          'Gather resources & schedule first focus block',
          'Complete core execution milestone for "$g"',
          'Review quality, check off & wrap up',
        ]);
    });
  }

  @override
  void dispose() {
    _goalCtrl.dispose();
    _notesCtrl.dispose();
    _newStepCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueDate),
    );
    if (t == null) return;
    setState(() {
      _dueDate = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    });
  }

  Future<void> _launchWizardPlan() async {
    final provider = context.read<AuraProvider>();
    final title =
        _goalCtrl.text.trim().isEmpty ? 'Guided Goal Plan' : _goalCtrl.text.trim();
    final listId = switch (_category) {
      'work' || 'project' => 'work',
      'health' => 'health',
      _ => 'personal',
    };

    await provider.addFullTodo(
      title: title,
      notes: _notesCtrl.text.isNotEmpty
          ? _notesCtrl.text
          : 'Category: $_category · Built with AuraDay Smart To-Do Wizard',
      listId: listId,
      inMyDay: _inMyDay,
      isImportant: _isImportant,
      dueDate: _dueDate,
      reminderAt:
          _enableReminder ? _dueDate.subtract(const Duration(minutes: 30)) : null,
      priority: _priority,
      recurrenceConfig: _recurrence,
      stepTitles: _steps,
      alsoCreateCalendarBlock: _addCalendarBlock,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Scaffold(
      appBar: AppBar(title: const Text('Smart To-Do Wizard')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Row(
              children: List.generate(4, (i) {
                final active = i <= _step;
                return Expanded(
                  child: Container(
                    height: 6,
                    margin: EdgeInsets.only(right: i == 3 ? 0 : 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: active
                          ? aura.primaryAccent
                          : aura.primaryAccent.withValues(alpha: 0.18),
                    ),
                  ),
                );
              }),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: switch (_step) {
                0 => _buildStep1Goal(aura),
                1 => _buildStep2ScheduleAndRecurrence(aura),
                2 => _buildStep3Subtasks(aura),
                _ => _buildStep4Review(aura),
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (_step > 0)
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _step--),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Back'),
                    ),
                  const Spacer(),
                  if (_step < 3)
                    FilledButton.icon(
                      onPressed: () => setState(() => _step++),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Continue'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _launchWizardPlan,
                      icon: const Icon(Icons.rocket_launch_rounded),
                      label: const Text('Create Wizard Plan'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep1Goal(AuraPalette aura) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 1 · What do you want to accomplish?',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _goalCtrl,
          decoration: InputDecoration(
            labelText: 'Describe your goal',
            hintText: 'e.g., Finish research paper, Plan vacation...',
            prefixIcon: const Icon(Icons.auto_awesome_rounded),
            suffixIcon: IconButton(
              icon: const Icon(Icons.auto_fix_high_rounded),
              tooltip: 'Auto-generate steps',
              onPressed: () => _autoGenerateFromCustomGoal(_goalCtrl.text),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text('Task Category', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _categories
              .map(
                (c) => ChoiceChip(
                  avatar: Icon(c.$3, size: 16),
                  label: Text(c.$2),
                  selected: _category == c.$1,
                  onSelected: (_) => setState(() => _category = c.$1),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 18),
        Text('Quick Wizard Examples',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        ..._presets.map(
          (p) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: aura.primaryAccent.withValues(alpha: 0.16),
                foregroundColor: aura.primaryAccent,
                child: const Icon(Icons.auto_awesome_rounded, size: 18),
              ),
              title: Text(p.title),
              subtitle: Text(
                '${p.subtasks.length} auto-subtasks · ${p.priority.label} priority · Due in ${p.daysOut}d',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => setState(() => _applyPreset(p)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep2ScheduleAndRecurrence(AuraPalette aura) {
    const dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 2 · Deadline, Priority & Recurrence',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 14),
        Text('Priority', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: TaskPriority.values
              .map(
                (p) => ChoiceChip(
                  label: Text(p.label),
                  selected: _priority == p,
                  selectedColor: priorityColor(p).withValues(alpha: 0.25),
                  onSelected: (_) => setState(() => _priority = p),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.event_rounded, color: aura.primaryAccent),
                title: const Text('Deadline'),
                subtitle: Text(DateFormat('EEE, MMM d, y · h:mm a').format(_dueDate)),
                trailing: const Icon(Icons.edit_calendar_rounded),
                onTap: _pickDueDate,
              ),
              const Divider(height: 1),
              SwitchListTile(
                value: _enableReminder,
                onChanged: (v) => setState(() => _enableReminder = v),
                title: const Text('Smart Reminder (30 min before)'),
              ),
              SwitchListTile(
                value: _addCalendarBlock,
                onChanged: (v) => setState(() => _addCalendarBlock = v),
                title: const Text('Add time block to Calendar'),
              ),
              SwitchListTile(
                value: _inMyDay,
                onChanged: (v) => setState(() => _inMyDay = v),
                title: const Text('Include in My Day & Morning Briefing'),
              ),
              SwitchListTile(
                value: _isImportant,
                onChanged: (v) => setState(() => _isImportant = v),
                title: const Text('Star as Important'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Recurring Schedule', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final entry in const [
                      (RecurrenceFrequency.none, 'None'),
                      (RecurrenceFrequency.daily, 'Every day'),
                      (RecurrenceFrequency.weekdays, 'Weekdays'),
                      (RecurrenceFrequency.weekly, 'Weekly'),
                      (RecurrenceFrequency.monthly, 'Monthly'),
                      (RecurrenceFrequency.yearly, 'Yearly'),
                      (RecurrenceFrequency.custom, 'Custom'),
                    ])
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: _recurrence.frequency == entry.$1,
                        onSelected: (_) => setState(() {
                          _recurrence = _recurrence.copyWith(
                            frequency: entry.$1,
                            weekdays: entry.$1 == RecurrenceFrequency.weekdays
                                ? const [1, 2, 3, 4, 5]
                                : _recurrence.weekdays,
                          );
                        }),
                      ),
                  ],
                ),
                if (_recurrence.isRecurring) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('Every '),
                      SizedBox(
                        width: 60,
                        child: DropdownButton<int>(
                          value: _recurrence.interval.clamp(1, 12),
                          items: List.generate(
                            12,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text('${i + 1}'),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _recurrence =
                                  _recurrence.copyWith(interval: v));
                            }
                          },
                        ),
                      ),
                      if (_recurrence.frequency == RecurrenceFrequency.custom)
                        DropdownButton<RecurrenceUnit>(
                          value: _recurrence.customUnit,
                          items: RecurrenceUnit.values
                              .map((u) => DropdownMenuItem(
                                    value: u,
                                    child: Text(u.name),
                                  ))
                              .toList(),
                          onChanged: (u) {
                            if (u != null) {
                              setState(() => _recurrence =
                                  _recurrence.copyWith(customUnit: u));
                            }
                          },
                        ),
                    ],
                  ),
                  if (_recurrence.frequency == RecurrenceFrequency.weekly ||
                      (_recurrence.frequency == RecurrenceFrequency.custom &&
                          _recurrence.customUnit == RecurrenceUnit.weeks)) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: List.generate(7, (idx) {
                        final wd = idx + 1;
                        final active = _recurrence.weekdays.contains(wd);
                        return FilterChip(
                          label: Text(dayLetters[idx]),
                          showCheckmark: false,
                          selected: active,
                          onSelected: (v) {
                            final next = List<int>.from(_recurrence.weekdays);
                            if (v) {
                              if (!next.contains(wd)) next.add(wd);
                            } else {
                              next.remove(wd);
                            }
                            next.sort();
                            setState(() => _recurrence =
                                _recurrence.copyWith(weekdays: next));
                          },
                        );
                      }),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Active rule: ${_recurrence.humanSummary}',
                    style: TextStyle(
                      color: aura.primaryAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Subtasks(AuraPalette aura) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 3 · Suggested Subtasks (${_steps.length})',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newStepCtrl,
                decoration: const InputDecoration(
                  hintText: 'Add custom subtask...',
                  prefixIcon: Icon(Icons.add_task_rounded),
                ),
                onSubmitted: (_) => _addStep(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _addStep, child: const Text('Add')),
          ],
        ),
        const SizedBox(height: 12),
        ..._steps.asMap().entries.map(
              (entry) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: aura.primaryAccent.withValues(alpha: 0.16),
                    child: Text(
                      '${entry.key + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: aura.primaryAccent,
                      ),
                    ),
                  ),
                  title: Text(entry.value),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () =>
                        setState(() => _steps.removeAt(entry.key)),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  void _addStep() {
    final t = _newStepCtrl.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _steps.add(t);
      _newStepCtrl.clear();
    });
  }

  Widget _buildStep4Review(AuraPalette aura) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 4 · Ready to Launch',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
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
              Text(
                _goalCtrl.text.trim().isEmpty
                    ? 'Guided Goal Plan'
                    : _goalCtrl.text.trim(),
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                '${_priority.label} Priority · Due ${DateFormat('MMM d · h:mm a').format(_dueDate)} · ${_recurrence.humanSummary}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('${_steps.length} Auto-Generated Subtasks',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        ..._steps.map(
          (s) => ListTile(
            dense: true,
            leading: Icon(Icons.check_circle_outline_rounded,
                color: aura.primaryAccent),
            title: Text(s),
          ),
        ),
      ],
    );
  }
}
