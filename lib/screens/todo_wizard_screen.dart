import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/shared_widgets.dart';

class TodoWizardScreen extends StatefulWidget {
  const TodoWizardScreen({super.key});

  @override
  State<TodoWizardScreen> createState() => _TodoWizardScreenState();
}

class _TodoWizardScreenState extends State<TodoWizardScreen> {
  int _step = 0;
  WizardTemplate _selectedTemplate = AuraProvider.wizardTemplates.first;

  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  final _newStepController = TextEditingController();

  String _listId = 'work';
  TaskPriority _priority = TaskPriority.high;
  RecurrenceRule _recurrence = RecurrenceRule.none;
  DateTime _dueDate = DateTime.now().add(const Duration(hours: 2));
  final int _estimatedMinutes = 30;
  bool _inMyDay = true;
  bool _isImportant = true;
  bool _addCalendarBlock = true;
  final List<String> _steps = [];

  @override
  void initState() {
    super.initState();
    _applyTemplate(_selectedTemplate);
  }

  void _applyTemplate(WizardTemplate tpl) {
    _selectedTemplate = tpl;
    _listId = tpl.defaultListId;
    _priority = tpl.defaultPriority;
    _recurrence = tpl.defaultRecurrence;
    if (_titleController.text.isEmpty ||
        AuraProvider.wizardTemplates.any((t) => t.name == _titleController.text)) {
      _titleController.text = tpl.name;
    }
    _steps
      ..clear()
      ..addAll(tpl.suggestedSteps);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _newStepController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueDate),
    );
    if (time == null) return;
    setState(() {
      _dueDate = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _launchWizardTask() async {
    final title = _titleController.text.trim().isEmpty
        ? _selectedTemplate.name
        : _titleController.text.trim();
    await context.read<AuraProvider>().addFullTodo(
          title: title,
          notes: _notesController.text,
          listId: _listId,
          inMyDay: _inMyDay,
          isImportant: _isImportant,
          dueDate: _dueDate,
          priority: _priority,
          recurrence: _recurrence,
          stepTitles: _steps,
          estimatedMinutes: _estimatedMinutes,
          alsoCreateCalendarBlock: _addCalendarBlock,
        );
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    final lists = context.watch<AuraProvider>().lists;

    return Scaffold(
      appBar: AppBar(
        title: const Text('To-Do Wizard'),
        centerTitle: false,
      ),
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
                0 => _buildTemplateStep(aura),
                1 => _buildDetailsStep(aura, lists),
                2 => _buildSubtasksStep(aura),
                _ => _buildReviewStep(aura, lists),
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
                      onPressed: _launchWizardTask,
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

  Widget _buildTemplateStep(AuraPalette aura) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 1 · Choose a To-Do Wizard',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Pick a smart blueprint or start blank — AuraDay pre-builds actionable subtasks for you.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.7),
              ),
        ),
        const SizedBox(height: 16),
        ...AuraProvider.wizardTemplates.map((tpl) {
          final selected = tpl.id == _selectedTemplate.id;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: selected ? aura.primaryAccent : aura.glassBorder,
                width: selected ? 2 : 1,
              ),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: CircleAvatar(
                backgroundColor: aura.primaryAccent.withValues(alpha: 0.18),
                foregroundColor: aura.primaryAccent,
                child: Icon(iconFromName(tpl.iconName)),
              ),
              title: Text(
                tpl.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text('${tpl.subtitle} · ${tpl.suggestedSteps.length} steps'),
              trailing: selected
                  ? Icon(Icons.check_circle_rounded, color: aura.primaryAccent)
                  : const Icon(Icons.chevron_right_rounded),
              onTap: () => setState(() => _applyTemplate(tpl)),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDetailsStep(AuraPalette aura, List<TodoListModel> lists) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 2 · Goal, Priority & Schedule',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _titleController,
          decoration: const InputDecoration(
            labelText: 'Goal or Task Title',
            prefixIcon: Icon(Icons.flag_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notesController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Notes or context (optional)',
            prefixIcon: Icon(Icons.notes_rounded),
          ),
        ),
        const SizedBox(height: 16),
        Text('List', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: lists
              .map(
                (l) => ChoiceChip(
                  label: Text(l.name),
                  avatar: Icon(iconFromName(l.iconName), size: 16),
                  selected: _listId == l.id,
                  onSelected: (_) => setState(() => _listId = l.id),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 16),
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
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.event_rounded, color: aura.primaryAccent),
                title: const Text('Due Date & Time'),
                subtitle: Text(DateFormat('EEE, MMM d · h:mm a').format(_dueDate)),
                trailing: const Icon(Icons.edit_calendar_rounded),
                onTap: _pickDueDate,
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.repeat_rounded, color: aura.secondaryAccent),
                title: const Text('Recurrence'),
                trailing: DropdownButton<RecurrenceRule>(
                  value: _recurrence,
                  underline: const SizedBox.shrink(),
                  items: RecurrenceRule.values
                      .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _recurrence = val);
                  },
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                value: _addCalendarBlock,
                onChanged: (v) => setState(() => _addCalendarBlock = v),
                title: const Text('Block focus time on Calendar'),
                subtitle: Text('$_estimatedMinutes min calendar session'),
              ),
              SwitchListTile(
                value: _inMyDay,
                onChanged: (v) => setState(() => _inMyDay = v),
                title: const Text('Include in My Day & Morning Briefing'),
              ),
              SwitchListTile(
                value: _isImportant,
                onChanged: (v) => setState(() => _isImportant = v),
                title: const Text('Mark as Important'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSubtasksStep(AuraPalette aura) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 3 · Break Into Tickable Subtasks',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Edit, remove, or add your own steps. You can tick each one off directly from your dashboard.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.7),
              ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newStepController,
                decoration: const InputDecoration(
                  hintText: 'Add a subtask step...',
                  prefixIcon: Icon(Icons.add_task_rounded),
                ),
                onSubmitted: (_) => _addStep(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _addStep,
              child: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ..._steps.asMap().entries.map((entry) {
          final index = entry.key;
          final text = entry.value;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: aura.primaryAccent.withValues(alpha: 0.16),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: aura.primaryAccent,
                  ),
                ),
              ),
              title: Text(text),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => setState(() => _steps.removeAt(index)),
              ),
            ),
          );
        }),
      ],
    );
  }

  void _addStep() {
    final text = _newStepController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _steps.add(text);
      _newStepController.clear();
    });
  }

  Widget _buildReviewStep(AuraPalette aura, List<TodoListModel> lists) {
    final listName = lists
        .firstWhere((l) => l.id == _listId, orElse: () => lists.first)
        .name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 4 · Ready to Launch',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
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
                _titleController.text.trim().isEmpty
                    ? _selectedTemplate.name
                    : _titleController.text.trim(),
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _HeroPill(label: listName),
                  _HeroPill(label: '${_priority.label} Priority'),
                  _HeroPill(label: DateFormat('MMM d · h:mm a').format(_dueDate)),
                  if (_addCalendarBlock) const _HeroPill(label: 'Calendar Blocked'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '${_steps.length} Subtasks Included',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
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

class _HeroPill extends StatelessWidget {
  final String label;
  const _HeroPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
