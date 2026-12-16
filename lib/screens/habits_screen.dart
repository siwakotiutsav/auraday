import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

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
            hintText: 'e.g., Read 15 pages, Walk 30 minutes, Meditate 10m',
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
    final now = DateTime.now();
    final activeHabits = provider.habits.where((h) => !h.isPaused).toList();
    final doneToday = activeHabits.where((h) => h.isDoneOn(now)).length;
    final ratio = activeHabits.isEmpty ? 0.0 : doneToday / activeHabits.length;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Habits',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      'Daily routines, 7-day streaks & consistency tracking',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showAddHabitDialog(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New Habit'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Streak Summary Card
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
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TODAY\'S HABIT MOMENTUM',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        activeHabits.isEmpty
                            ? 'Build your first daily habit'
                            : '$doneToday of ${activeHabits.length} completed today',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Top Streak: ${provider.topHabitStreak} days',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 58,
                  height: 58,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: ratio,
                        strokeWidth: 6,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        valueColor: const AlwaysStoppedAnimation(Colors.white),
                      ),
                      Center(
                        child: Text(
                          '${(ratio * 100).round()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          if (provider.habits.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.local_fire_department_outlined,
                      size: 42,
                      color: aura.primaryAccent.withValues(alpha: 0.7),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No habits added yet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Create a habit here or ask the floating Koshira Assistant to create and track habits for you.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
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
              final streak = habit.currentStreak(now);
              final done = habit.isDoneOn(now);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: habit.isPaused
                                ? null
                                : () => provider.toggleHabitToday(habit.id),
                            icon: Icon(
                              done
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: habit.isPaused
                                  ? Colors.grey
                                  : (done
                                      ? aura.googleBadge
                                      : aura.primaryAccent),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  habit.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        color: habit.isPaused
                                            ? Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.color
                                            : null,
                                      ),
                                ),
                                Text(
                                  habit.isPaused
                                      ? 'Paused'
                                      : '$streak-day streak · ${done ? 'Done today' : 'Pending today'}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip:
                                habit.isPaused ? 'Resume habit' : 'Pause habit',
                            onPressed: () => provider.setHabitPaused(
                              habit.id,
                              !habit.isPaused,
                            ),
                            icon: Icon(
                              habit.isPaused
                                  ? Icons.play_arrow_rounded
                                  : Icons.pause_rounded,
                              size: 20,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete habit',
                            onPressed: () => provider.deleteHabit(habit.id),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // 7-day visual streak strip
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(7, (idx) {
                          final day = now.subtract(Duration(days: 6 - idx));
                          final hit = habit.isDoneOn(day);
                          const letters = [
                            '',
                            'M',
                            'T',
                            'W',
                            'T',
                            'F',
                            'S',
                            'S',
                          ];
                          return Column(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: hit
                                      ? aura.primaryAccent
                                      : aura.primaryAccent
                                          .withValues(alpha: 0.12),
                                ),
                                child: Icon(
                                  hit
                                      ? Icons.check_rounded
                                      : Icons.circle_outlined,
                                  size: 14,
                                  color: hit ? Colors.white : aura.primaryAccent,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                letters[day.weekday],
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
