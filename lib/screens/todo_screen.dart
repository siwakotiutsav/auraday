import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/account_profile_sheet.dart';
import '../widgets/shared_widgets.dart';
import 'reminders_screen.dart';
import 'todo_wizard_screen.dart';

class TodoScreen extends StatefulWidget {
  final VoidCallback onJumpToFocus;
  final VoidCallback? onJumpToSettings;

  const TodoScreen({
    super.key,
    required this.onJumpToFocus,
    this.onJumpToSettings,
  });

  @override
  State<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends State<TodoScreen> {
  String _selectedView = 'my_day';
  String _searchQuery = '';

  void _openWizard() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const TodoWizardScreen()),
    );
  }

  Future<void> _showCreateListDialog() async {
    final controller = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create New To-Do List'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g., Reading, Side Hustle, Home',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (created != null && created.isNotEmpty && mounted) {
      final list =
          await context.read<AuraProvider>().createList(created, 'list', 0xFF9333EA);
      setState(() => _selectedView = list.id);
    }
  }

  void _openTaskDetail(TodoItem task) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TaskDetailSheet(
        taskId: task.id,
        onJumpToFocus: widget.onJumpToFocus,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;

    final List<TodoItem> visibleTodos = switch (_selectedView) {
      'my_day' => provider.myDayTodos,
      'important' => provider.importantTodos,
      'planned' => provider.plannedTodos,
      'from_calendars' => provider.calendarSyncedTodos,
      'all' => provider.todos,
      _ => provider.todosForList(_selectedView),
    };

    final filtered = _searchQuery.trim().isEmpty
        ? visibleTodos
        : visibleTodos
            .where((t) =>
                t.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                t.notes.toLowerCase().contains(_searchQuery.toLowerCase()))
            .toList();

    final viewTitle = switch (_selectedView) {
      'my_day' => 'My Day',
      'important' => 'Important',
      'planned' => 'Planned',
      'from_calendars' => 'From Outlook & Google',
      'all' => 'All Tasks',
      _ => provider.lists
          .firstWhere(
            (l) => l.id == _selectedView,
            orElse: () => const TodoListModel(
              id: 'all',
              name: 'All Tasks',
              iconName: 'list',
              colorValue: 0xFF8B5CF6,
            ),
          )
          .name,
    };

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Page Title on its own dedicated top row
                  Text(
                    viewTitle,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${filtered.where((t) => !t.isCompleted).length} remaining · ${filtered.where((t) => t.isCompleted).length} done · '
                    '${provider.weather.displayTemp(provider.useFahrenheit).round()}${provider.useFahrenheit ? '°F' : '°C'} ${provider.weather.city}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),

                  // Dedicated Action Buttons Row underneath title
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _openWizard,
                          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                          label: const Text('To-Do Wizard'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: _showCreateListDialog,
                          icon: const Icon(Icons.create_new_folder_outlined,
                              size: 18),
                          label: const Text('New List'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () {
                            showDialog<void>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Row(
                                  children: [
                                    Icon(Icons.wb_sunny_rounded),
                                    SizedBox(width: 8),
                                    Text('Morning Briefing'),
                                  ],
                                ),
                                content: SingleChildScrollView(
                                  child: SelectableText(
                                    provider.currentBriefingText,
                                    style: const TextStyle(height: 1.5),
                                  ),
                                ),
                                actions: [
                                  TextButton.icon(
                                    onPressed: () {
                                      if (provider.isSpeaking) {
                                        provider.stopSpeaking();
                                      } else {
                                        provider.speakMorningBriefing();
                                      }
                                    },
                                    icon: Icon(
                                      provider.isSpeaking
                                          ? Icons.stop_rounded
                                          : Icons.volume_up_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      provider.isSpeaking ? 'Stop' : 'Speak',
                                    ),
                                  ),
                                  if (widget.onJumpToSettings != null)
                                    TextButton(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        widget.onJumpToSettings!();
                                      },
                                      child: const Text('Settings'),
                                    ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Done'),
                                  ),
                                ],
                              ),
                            );
                          },
                          icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                          label: const Text('Briefing'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RemindersScreen(),
                            ),
                          ),
                          icon: Badge(
                            isLabelVisible: provider.activeReminders.isNotEmpty,
                            label: Text('${provider.activeReminders.length}'),
                            child: const Icon(Icons.notifications_outlined,
                                size: 18),
                          ),
                          label: const Text('Reminders'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => showAccountProfileSheet(context),
                          icon: Icon(
                            provider.userProfile.isSignedIn
                                ? Icons.account_circle_rounded
                                : Icons.account_circle_outlined,
                            size: 18,
                            color: provider.userProfile.isSignedIn
                                ? aura.primaryAccent
                                : null,
                          ),
                          label: const Text('Account'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _ViewChip(
                          label: 'My Day',
                          icon: Icons.wb_sunny_rounded,
                          count: provider.myDayTodos
                              .where((t) => !t.isCompleted)
                              .length,
                          selected: _selectedView == 'my_day',
                          onTap: () => setState(() => _selectedView = 'my_day'),
                        ),
                        _ViewChip(
                          label: 'Important',
                          icon: Icons.star_rounded,
                          count: provider.importantTodos.length,
                          selected: _selectedView == 'important',
                          onTap: () =>
                              setState(() => _selectedView = 'important'),
                        ),
                        _ViewChip(
                          label: 'Planned',
                          icon: Icons.calendar_month_rounded,
                          count: provider.plannedTodos
                              .where((t) => !t.isCompleted)
                              .length,
                          selected: _selectedView == 'planned',
                          onTap: () =>
                              setState(() => _selectedView = 'planned'),
                        ),
                        _ViewChip(
                          label: 'From Calendars',
                          icon: Icons.sync_rounded,
                          count: provider.calendarSyncedTodos
                              .where((t) => !t.isCompleted)
                              .length,
                          selected: _selectedView == 'from_calendars',
                          accent: aura.outlookBadge,
                          onTap: () =>
                              setState(() => _selectedView = 'from_calendars'),
                        ),
                        _ViewChip(
                          label: 'All Tasks',
                          icon: Icons.inbox_rounded,
                          count: provider.todos
                              .where((t) => !t.isCompleted)
                              .length,
                          selected: _selectedView == 'all',
                          onTap: () => setState(() => _selectedView = 'all'),
                        ),
                        ...provider.lists.map(
                          (list) => _ViewChip(
                            label: list.name,
                            icon: iconFromName(list.iconName),
                            count: provider
                                .todosForList(list.id)
                                .where((t) => !t.isCompleted)
                                .length,
                            selected: _selectedView == list.id,
                            onTap: () =>
                                setState(() => _selectedView = list.id),
                          ),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('New Project / List'),
                          onPressed: _showCreateListDialog,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  QuickAddTaskBar(
                    defaultListId:
                        provider.lists.any((l) => l.id == _selectedView)
                            ? _selectedView
                            : '',
                    onOpenWizard: _openWizard,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: const InputDecoration(
                      hintText: 'Filter tasks or notes...',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (filtered.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 56,
                        color: aura.primaryAccent.withValues(alpha: 0.45),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Your workspace is clean',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Use Quick Add above, create a project list, or launch the Smart To-Do Wizard to plan a goal.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 14),
                      FilledButton.tonalIcon(
                        onPressed: _openWizard,
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: const Text('Launch Smart To-Do Wizard'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
              sliver: SliverList.builder(
                itemCount: filtered.length,
                itemBuilder: (context, idx) {
                  final task = filtered[idx];
                  return AuraTaskCard(
                    task: task,
                    onOpenDetail: () => _openTaskDetail(task),
                    onStartFocus: () {
                      provider.bindTaskToFocus(task);
                      widget.onJumpToFocus();
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ViewChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final int count;
  final bool selected;
  final Color? accent;
  final VoidCallback onTap;

  const _ViewChip({
    required this.label,
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    final color = accent ?? aura.primaryAccent;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: selected,
        selectedColor: color.withValues(alpha: 0.22),
        avatar: Icon(icon, size: 16, color: selected ? color : null),
        label: Text('$label ($count)'),
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _TaskDetailSheet extends StatefulWidget {
  final String taskId;
  final VoidCallback onJumpToFocus;

  const _TaskDetailSheet({
    required this.taskId,
    required this.onJumpToFocus,
  });

  @override
  State<_TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends State<_TaskDetailSheet> {
  final _subTaskController = TextEditingController();
  late TextEditingController _notesController;
  bool _notesInit = false;

  @override
  void dispose() {
    _subTaskController.dispose();
    if (_notesInit) _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final matches = provider.todos.where((t) => t.id == widget.taskId);
    if (matches.isEmpty) {
      return const SizedBox(height: 120, child: Center(child: Text('Task removed')));
    }
    final task = matches.first;
    final aura = context.aura;
    if (!_notesInit) {
      _notesController = TextEditingController(text: task.notes);
      _notesInit = true;
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                SourceBadge(source: task.source),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.timer_rounded),
                  tooltip: 'Focus on this task',
                  color: aura.primaryAccent,
                  onPressed: () {
                    provider.bindTaskToFocus(task);
                    Navigator.pop(context);
                    widget.onJumpToFocus();
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: Colors.redAccent,
                  onPressed: () async {
                    await provider.deleteTodo(task.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              task.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  label: const Text('My Day'),
                  avatar: const Icon(Icons.wb_sunny_rounded, size: 16),
                  selected: task.inMyDay,
                  onSelected: (v) =>
                      provider.updateTodo(task.copyWith(inMyDay: v)),
                ),
                FilterChip(
                  label: const Text('Important'),
                  avatar: const Icon(Icons.star_rounded, size: 16),
                  selected: task.isImportant,
                  onSelected: (_) => provider.toggleTodoImportant(task.id),
                ),
                ActionChip(
                  avatar: const Icon(Icons.event_rounded, size: 16),
                  label: Text(
                    task.dueDate != null
                        ? DateFormat('MMM d · h:mm a').format(task.dueDate!)
                        : 'Set Due Date',
                  ),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: task.dueDate ?? DateTime.now(),
                      firstDate: DateTime.now().subtract(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (d == null || !context.mounted) return;
                    final t = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(
                        task.dueDate ?? DateTime.now(),
                      ),
                    );
                    final combined = DateTime(
                      d.year,
                      d.month,
                      d.day,
                      t?.hour ?? 9,
                      t?.minute ?? 0,
                    );
                    await provider.updateTodo(task.copyWith(dueDate: combined));
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Priority', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: TaskPriority.values
                  .map(
                    (p) => ChoiceChip(
                      label: Text(p.label),
                      selected: task.priority == p,
                      onSelected: (_) =>
                          provider.updateTodo(task.copyWith(priority: p)),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 18),
            Text(
              'Subtasks (${task.completedSubTaskCount}/${task.subTasks.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ...task.subTasks.map(
              (sub) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Checkbox(
                  value: sub.isCompleted,
                  onChanged: (_) => provider.toggleSubTask(task.id, sub.id),
                ),
                title: Text(
                  sub.title,
                  style: TextStyle(
                    decoration:
                        sub.isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => provider.removeSubTask(task.id, sub.id),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _subTaskController,
                    decoration: const InputDecoration(
                      hintText: 'Add a step...',
                      isDense: true,
                    ),
                    onSubmitted: (v) async {
                      await provider.addSubTask(task.id, v);
                      _subTaskController.clear();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () async {
                    await provider.addSubTask(task.id, _subTaskController.text);
                    _subTaskController.clear();
                  },
                  child: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes',
                alignLabelWithHint: true,
              ),
              onChanged: (v) => provider.updateTodo(task.copyWith(notes: v)),
            ),
          ],
        ),
      ),
    );
  }
}
