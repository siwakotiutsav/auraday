import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/shared_widgets.dart';
import 'calendar_wizard_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDay = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  TaskSource? _sourceFilter;

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _showAddEventDialog() async {
    final titleCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    TimeOfDay startTime = const TimeOfDay(hour: 10, minute: 0);
    TimeOfDay endTime = const TimeOfDay(hour: 11, minute: 0);
    bool addToTodo = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Schedule New Event'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Event Title'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Location or Meeting Link',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: startTime,
                          );
                          if (picked != null) setState(() => startTime = picked);
                        },
                        child: Text('Start ${startTime.format(ctx)}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: endTime,
                          );
                          if (picked != null) setState(() => endTime = picked);
                        },
                        child: Text('End ${endTime.format(ctx)}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: addToTodo,
                  onChanged: (v) => setState(() => addToTodo = v),
                  title: const Text('Also add to Scheduled To-Dos'),
                ),
              ],
            ),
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
      ),
    );

    if (saved == true && titleCtrl.text.trim().isNotEmpty && mounted) {
      final s = DateTime(
        _selectedDay.year,
        _selectedDay.month,
        _selectedDay.day,
        startTime.hour,
        startTime.minute,
      );
      final e = DateTime(
        _selectedDay.year,
        _selectedDay.month,
        _selectedDay.day,
        endTime.hour,
        endTime.minute,
      );
      await context.read<AuraProvider>().addCalendarEvent(
            title: titleCtrl.text,
            location: locCtrl.text,
            startTime: s,
            endTime: e.isAfter(s) ? e : s.add(const Duration(hours: 1)),
            alsoAddToTodos: addToTodo,
          );
    }
  }

  Widget _buildMonthCalendarCard(AuraProvider provider, AuraPalette aura) {
    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday % 7; // Sun = 0 ... Sat = 6
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;
    final today = DateTime.now();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => setState(() {
                    _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month - 1,
                    );
                  }),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      DateFormat('MMMM yyyy').format(_focusedMonth),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _focusedMonth = DateTime(today.year, today.month);
                    _selectedDay = DateTime(today.year, today.month, today.day);
                  }),
                  child: const Text('Today'),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => setState(() {
                    _focusedMonth = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month + 1,
                    );
                  }),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                  .map(
                    (d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: totalCells,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: 1.05,
              ),
              itemBuilder: (context, idx) {
                final dayNum = idx - leadingBlanks + 1;
                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const SizedBox.shrink();
                }
                final date =
                    DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
                final isSelected = _sameDay(date, _selectedDay);
                final isToday = _sameDay(date, today);
                final events = provider.eventsForDay(date);
                final hasOutlook =
                    events.any((e) => e.source == TaskSource.outlook);
                final hasGoogle =
                    events.any((e) => e.source == TaskSource.google);
                final hasLocal =
                    events.any((e) => e.source == TaskSource.local);

                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _selectedDay = date),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: isSelected
                          ? aura.primaryAccent
                          : isToday
                              ? aura.primaryAccent.withValues(alpha: 0.16)
                              : Colors.transparent,
                      border: isToday && !isSelected
                          ? Border.all(color: aura.primaryAccent, width: 1.2)
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$dayNum',
                          style: TextStyle(
                            fontWeight: isSelected || isToday
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: isSelected ? Colors.white : null,
                          ),
                        ),
                        if (events.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (hasOutlook)
                                _dot(isSelected ? Colors.white : aura.outlookBadge),
                              if (hasGoogle)
                                _dot(isSelected ? Colors.white : aura.googleBadge),
                              if (hasLocal)
                                _dot(isSelected ? Colors.white : aura.secondaryAccent),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color color) => Container(
        width: 5,
        height: 5,
        margin: const EdgeInsets.symmetric(horizontal: 1.5),
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;

    final dayEvents = provider.eventsForDay(_selectedDay).where((e) {
      if (_sourceFilter == null) return true;
      return e.source == _sourceFilter;
    }).toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'calendar_add_event_fab',
        onPressed: _showAddEventDialog,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Event'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Unified Calendar',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      provider.syncStatusMessage,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: provider.isSpeaking
                    ? 'Stop reading schedule'
                    : 'Read schedule aloud',
                icon: Icon(
                  provider.isSpeaking
                      ? Icons.stop_rounded
                      : Icons.volume_up_rounded,
                ),
                onPressed: () {
                  if (provider.isSpeaking) {
                    provider.stopSpeaking();
                  } else {
                    provider.speakDaySchedule(_selectedDay);
                  }
                },
              ),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CalendarWizardScreen(),
                  ),
                ),
                icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                label: const Text('Wizard'),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: provider.isSyncingCalendar
                    ? null
                    : () => provider.syncCalendars(),
                icon: provider.isSyncingCalendar
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_rounded, size: 18),
                label: const Text('Sync'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All Sources'),
                  selected: _sourceFilter == null,
                  onSelected: (_) => setState(() => _sourceFilter = null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Outlook'),
                  avatar: Icon(Icons.mail_outline_rounded,
                      size: 16, color: aura.outlookBadge),
                  selected: _sourceFilter == TaskSource.outlook,
                  onSelected: (_) =>
                      setState(() => _sourceFilter = TaskSource.outlook),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Google Calendar'),
                  avatar: Icon(Icons.event_available_rounded,
                      size: 16, color: aura.googleBadge),
                  selected: _sourceFilter == TaskSource.google,
                  onSelected: (_) =>
                      setState(() => _sourceFilter = TaskSource.google),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Koshira Local'),
                  avatar: Icon(Icons.auto_awesome_rounded,
                      size: 16, color: aura.localBadge),
                  selected: _sourceFilter == TaskSource.local,
                  onSelected: (_) =>
                      setState(() => _sourceFilter = TaskSource.local),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _buildMonthCalendarCard(provider, aura),
          const SizedBox(height: 16),
          Text(
            DateFormat('EEEE, MMMM d').format(_selectedDay),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (dayEvents.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No events scheduled on this day.'),
              ),
            )
          else
            ...dayEvents.map(
              (evt) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SourceBadge(source: evt.source),
                          const Spacer(),
                          Text(
                            '${DateFormat('h:mm a').format(evt.startTime)} – ${DateFormat('h:mm a').format(evt.endTime)}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              evt.title,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    decoration: evt.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy into To-Do List',
                            icon: const Icon(Icons.playlist_add_rounded),
                            color: aura.primaryAccent,
                            onPressed: () async {
                              await provider.convertEventToTodo(evt);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Added to "From Outlook & Google" To-Dos',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                          Checkbox(
                            value: evt.isCompleted,
                            onChanged: (_) =>
                                provider.toggleCalendarEventCompleted(evt.id),
                          ),
                        ],
                      ),
                      if (evt.location.isNotEmpty)
                        Row(
                          children: [
                            const Icon(Icons.place_outlined, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              evt.location,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      if (evt.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          evt.description,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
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
