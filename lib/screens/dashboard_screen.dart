import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/weather_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/account_profile_sheet.dart';
import '../widgets/shared_widgets.dart';
import 'calendar_wizard_screen.dart';
import 'product_tour_screen.dart';
import 'reminders_screen.dart';
import 'research_detox_screens.dart';
import 'todo_wizard_screen.dart';
import 'updates_screen.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback? onJumpToTodo;
  final VoidCallback onJumpToCalendar;
  final VoidCallback? onJumpToAi;
  final VoidCallback onJumpToFocus;
  final VoidCallback onJumpToAlarm;
  final VoidCallback? onJumpToSettings;

  const DashboardScreen({
    super.key,
    this.onJumpToTodo,
    required this.onJumpToCalendar,
    this.onJumpToAi,
    required this.onJumpToFocus,
    required this.onJumpToAlarm,
    this.onJumpToSettings,
  });

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  IconData _weatherIcon(int code) {
    if (code == 0 || code == 1) return Icons.wb_sunny_rounded;
    if (code == 2 || code == 3) return Icons.cloud_rounded;
    if (code >= 51 && code <= 82) return Icons.umbrella_rounded;
    if (code >= 95) return Icons.thunderstorm_rounded;
    return Icons.wb_cloudy_rounded;
  }

  Future<void> _showCitySearchDialog(BuildContext context) async {
    final controller = TextEditingController();
    List<CitySearchResult> results = [];
    bool searching = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Choose Weather Location'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'Search city (e.g., Seattle, London, Tokyo)',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search_rounded),
                      onPressed: () async {
                        setState(() => searching = true);
                        final found =
                            await WeatherService.searchCities(controller.text);
                        setState(() {
                          results = found;
                          searching = false;
                        });
                      },
                    ),
                  ),
                  onSubmitted: (v) async {
                    setState(() => searching = true);
                    final found = await WeatherService.searchCities(v);
                    setState(() {
                      results = found;
                      searching = false;
                    });
                  },
                ),
                const SizedBox(height: 12),
                if (searching)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  )
                else if (results.isEmpty)
                  const Text(
                    'Powered by Open-Meteo (free live forecast, no API key needed).',
                    style: TextStyle(fontSize: 12),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: results.length,
                      itemBuilder: (_, i) {
                        final r = results[i];
                        return ListTile(
                          leading: const Icon(Icons.location_on_rounded),
                          title: Text(r.displayLabel),
                          onTap: () {
                            Navigator.pop(ctx);
                            context.read<AuraProvider>().refreshWeather(
                                  city: r.displayLabel,
                                  latitude: r.latitude,
                                  longitude: r.longitude,
                                );
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final weather = provider.weather;
    final useF = provider.useFahrenheit;
    final unit = useF ? '°F' : '°C';
    final todayEvents = provider.todayEvents;
    final todayTodos = provider.myDayTodos;
    final syncedCalendarTodos = provider.calendarSyncedTodos;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            provider.refreshWeather(),
            provider.syncCalendars(),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
          children: [
            // Non-intrusive Update Banner (honors Skip Version & Remind Me Later)
            if (provider.shouldShowUpdatePrompt &&
                provider.availableUpdate != null) ...[
              Card(
                color: aura.primaryAccent.withValues(alpha: 0.16),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.system_update_alt_rounded,
                              color: aura.primaryAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Koshira v${provider.availableUpdate!.latestVersion} is available',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilledButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const UpdatesScreen(),
                              ),
                            ),
                            child: const Text('Update Now'),
                          ),
                          OutlinedButton(
                            onPressed: provider.remindUpdateLater,
                            child: const Text('Remind Me Later'),
                          ),
                          TextButton(
                            onPressed: () => provider.skipUpdateVersion(
                              provider.availableUpdate!.latestVersion,
                            ),
                            child: const Text('Skip Version'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // 1. TODAY'S OVERVIEW — Dynamic Purple Morning Hero Banner
            Text(
              "Today's Overview",
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  colors: aura.heroGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: aura.primaryAccent.withValues(alpha: 0.35),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${DateFormat('EEEE, MMM d').format(DateTime.now())} · ${provider.activeAtmosphere.label}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Reminders & Notification Center',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RemindersScreen(),
                          ),
                        ),
                        icon: Badge(
                          isLabelVisible: provider.activeReminders.isNotEmpty,
                          label: Text('${provider.activeReminders.length}'),
                          child: const Icon(
                            Icons.notifications_outlined,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const AccountAvatarButton(onHeroBackground: true),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_greeting()}${provider.briefingConfig.greetingName == 'there' ? '' : ', ${provider.briefingConfig.greetingName}'}',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(color: Colors.white),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${todayEvents.length} events · ${todayTodos.where((t) => !t.isCompleted).length} tasks remaining',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Daily completion ring
                      SizedBox(
                        width: 68,
                        height: 68,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 64,
                              height: 64,
                              child: CircularProgressIndicator(
                                value: provider.todayCompletionRatio,
                                strokeWidth: 6,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.2),
                                valueColor: const AlwaysStoppedAnimation(
                                  Colors.white,
                                ),
                              ),
                            ),
                            Text(
                              '${(provider.todayCompletionRatio * 100).round()}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF3B0764),
                        ),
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
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    onJumpToAlarm();
                                  },
                                  child: const Text('Configure'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Done'),
                                ),
                              ],
                            ),
                          );
                        },
                        icon: const Icon(Icons.wb_sunny_rounded),
                        label: const Text('View Morning Briefing'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                        ),
                        onPressed: onJumpToAlarm,
                        icon: const Icon(Icons.alarm_rounded, size: 18),
                        label: Text(
                          provider.alarms.any((a) => a.enabled)
                              ? 'Next: ${provider.alarms.firstWhere((a) => a.enabled).formattedTime}'
                              : 'Set Alarm',
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.local_fire_department_rounded,
                              color: Color(0xFFFBBF24),
                              size: 18,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${provider.topHabitStreak}d streak',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Live Weather + Weather-Aware Tip Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: aura.primaryAccent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            _weatherIcon(weather.weatherCode),
                            size: 28,
                            color: aura.primaryAccent,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      weather.city,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (weather.isLive
                                              ? aura.googleBadge
                                              : aura.secondaryAccent)
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      weather.isLive ? 'LIVE' : 'CACHED',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        color: weather.isLive
                                            ? aura.googleBadge
                                            : aura.secondaryAccent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${weather.condition} · H:${weather.displayHigh(useF).round()}$unit  L:${weather.displayLow(useF).round()}$unit · Rain ${weather.precipProbability}%',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${weather.displayTemp(useF).round()}$unit',
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(color: aura.primaryAccent),
                        ),
                        IconButton(
                          icon: provider.isLoadingWeather
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.location_searching_rounded),
                          tooltip: 'Change city',
                          onPressed: () => _showCitySearchDialog(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: aura.primaryAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.tips_and_updates_rounded,
                            size: 18,
                            color: aura.warmHighlight,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              weather.weatherAwareTip,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (weather.hourly.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 66,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: weather.hourly.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, idx) {
                            final h = weather.hourly[idx];
                            final temp =
                                useF ? (h.tempC * 9 / 5) + 32 : h.tempC;
                            final label = h.hour == 0
                                ? '12a'
                                : h.hour < 12
                                    ? '${h.hour}a'
                                    : h.hour == 12
                                        ? '12p'
                                        : '${h.hour - 12}p';
                            return Container(
                              width: 58,
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: aura.glassBorder),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    label,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Icon(
                                    _weatherIcon(h.weatherCode),
                                    size: 15,
                                    color: aura.secondaryAccent,
                                  ),
                                  Text(
                                    '${temp.round()}°',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Quick-Add with Natural Language + Wizard CTA
            QuickAddTaskBar(
              onOpenWizard: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TodoWizardScreen()),
              ),
            ),

            const SizedBox(height: 20),

            // 2. UPCOMING TASKS
            Row(
              children: [
                Icon(Icons.checklist_rounded,
                    size: 20, color: aura.primaryAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Upcoming Tasks',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${todayTodos.where((t) => t.isCompleted).length}/${todayTodos.length} done',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (onJumpToTodo != null) ...[
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: onJumpToTodo,
                    child: const Text('All Tasks'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            if (todayTodos.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded,
                              color: aura.primaryAccent),
                          const SizedBox(width: 8),
                          Text(
                            'Your workspace is clean and ready',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Add your first task with Quick Add above, build a guided plan with the Smart To-Do Wizard, or take the quick Product Tour.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const TodoWizardScreen(),
                              ),
                            ),
                            icon:
                                const Icon(Icons.auto_awesome_rounded, size: 18),
                            label: const Text('Smart To-Do Wizard'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    const ProductTourScreen(isModal: true),
                              ),
                            ),
                            icon: const Icon(Icons.explore_rounded, size: 18),
                            label: const Text('Product Tour'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )
            else
              ...todayTodos.take(6).map(
                    (task) => AuraTaskCard(
                      task: task,
                      onStartFocus: () {
                        provider.bindTaskToFocus(task);
                        onJumpToFocus();
                      },
                    ),
                  ),

            const SizedBox(height: 20),

            // 3. CALENDAR OVERVIEW
            Row(
              children: [
                Icon(Icons.calendar_month_rounded,
                    size: 20, color: aura.primaryAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Calendar Overview',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: onJumpToCalendar,
                  child: const Text('Full Calendar'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (todayEvents.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.event_available_rounded,
                        color: aura.primaryAccent.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'No calendar events today. Connect Google or Outlook Calendar or add an event.',
                        ),
                      ),
                      TextButton(
                        onPressed: onJumpToCalendar,
                        child: const Text('Open'),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...todayEvents.map(
                (evt) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Checkbox(
                      value: evt.isCompleted,
                      onChanged: (_) =>
                          provider.toggleCalendarEventCompleted(evt.id),
                    ),
                    title: Text(
                      evt.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        decoration:
                            evt.isCompleted ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    subtitle: Text(
                      '${DateFormat('h:mm a').format(evt.startTime)} – ${DateFormat('h:mm a').format(evt.endTime)}'
                      '${evt.location.isNotEmpty ? ' · ${evt.location}' : ''}',
                    ),
                    trailing: SourceBadge(source: evt.source, compact: true),
                  ),
                ),
              ),

            if (syncedCalendarTodos.isNotEmpty) ...[
              const SizedBox(height: 6),
              ...syncedCalendarTodos.take(2).map(
                    (task) => AuraTaskCard(
                      task: task,
                      onStartFocus: () {
                        provider.bindTaskToFocus(task);
                        onJumpToFocus();
                      },
                    ),
                  ),
            ],

            const SizedBox(height: 20),

            // 4. RESEARCH MODE SUMMARY
            _buildResearchModeSection(context, provider, aura),

            const SizedBox(height: 20),

            // 5. DETOX MODE SUMMARY
            _buildDetoxModeSection(context, provider, aura),

            const SizedBox(height: 20),

            // 6. HABITS
            Row(
              children: [
                Icon(Icons.local_fire_department_rounded,
                    size: 20, color: aura.warmHighlight),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Habits',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: onJumpToFocus,
                  child: const Text('Manage'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (provider.habits.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        color: aura.warmHighlight,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'No habits tracked yet. Add a daily habit to start your streak.',
                        ),
                      ),
                      TextButton(
                        onPressed: onJumpToFocus,
                        child: const Text('Add Habit'),
                      ),
                    ],
                  ),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: provider.habits.map((h) {
                  final done = h.isDoneOn(DateTime.now());
                  final streak = h.currentStreak(DateTime.now());
                  return FilterChip(
                    selected: done,
                    avatar: Icon(
                      iconFromName(h.iconName),
                      size: 16,
                      color: done ? aura.primaryAccent : null,
                    ),
                    label: Text('${h.title} · $streak d'),
                    onSelected: (_) => provider.toggleHabitToday(h.id),
                  );
                }).toList(),
              ),

            const SizedBox(height: 20),

            // 7. QUICK ACTIONS
            Row(
              children: [
                Icon(Icons.bolt_rounded, size: 20, color: aura.primaryAccent),
                const SizedBox(width: 8),
                Text(
                  'Quick Actions',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.auto_fix_high_rounded, size: 16),
                  label: const Text('To-Do Wizard'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const TodoWizardScreen()),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.timer_rounded, size: 16),
                  label: const Text('Focus Timer'),
                  onPressed: onJumpToFocus,
                ),
                if (onJumpToAi != null)
                  ActionChip(
                    avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text('AI Assistant'),
                    onPressed: onJumpToAi,
                  ),
                ActionChip(
                  avatar: const Icon(Icons.notifications_outlined, size: 16),
                  label: const Text('Reminders'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RemindersScreen()),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: const Text('Calendar Wizard'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CalendarWizardScreen(),
                    ),
                  ),
                ),
                if (onJumpToSettings != null)
                  ActionChip(
                    avatar: const Icon(Icons.settings_outlined, size: 16),
                    label: const Text('Settings'),
                    onPressed: onJumpToSettings,
                  ),
              ],
            ),

            const SizedBox(height: 20),

            // 8. MORNING BRIEFING SUMMARY
            _buildMorningBriefingSummaryCard(context, provider, aura),
          ],
        ),
      ),
    );
  }

  Widget _buildResearchModeSection(
    BuildContext context,
    AuraProvider provider,
    AuraPalette aura,
  ) {
    final rm = provider.researchMode;
    final activeFocusText = provider.isFocusRunning
        ? '${(provider.focusRemainingSeconds ~/ 60).toString().padLeft(2, '0')}:'
            '${(provider.focusRemainingSeconds % 60).toString().padLeft(2, '0')} (${provider.focusedTask?.title ?? 'Deep Work'})'
        : 'Idle';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.science_rounded, size: 20, color: aura.primaryAccent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Research Mode Summary',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ResearchDashboardScreen(
                    onJumpToFocus: onJumpToFocus,
                  ),
                ),
              ),
              child: const Text('Dashboard'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.folder_special_rounded,
                        size: 18, color: aura.primaryAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Current Project: ${rm.currentProject}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: aura.primaryAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Streak: ${rm.researchStreakDays} d',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: aura.primaryAccent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _MiniStatTile(
                      label: 'Focus Today',
                      value: '${provider.researchFocusMinutesToday} min',
                    ),
                    _MiniStatTile(
                      label: 'Focus This Week',
                      value: '${provider.researchFocusMinutesThisWeek} min',
                    ),
                    _MiniStatTile(
                      label: 'Research Tasks',
                      value: '${provider.researchTasksRemainingCount} remaining',
                    ),
                    _MiniStatTile(
                      label: 'Active Session',
                      value: activeFocusText,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () async {
                        await provider.startResearchFocusSession();
                        onJumpToFocus();
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Start Focus Session'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => showCreateResearchTaskDialog(context),
                      icon: const Icon(Icons.add_task_rounded, size: 18),
                      label: const Text('Create Research Task'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await provider.continuePreviousResearchSession();
                        onJumpToFocus();
                      },
                      icon: const Icon(Icons.replay_rounded, size: 16),
                      label: const Text('Continue Previous Session'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ResearchDashboardScreen(
                            onJumpToFocus: onJumpToFocus,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('Open Research Dashboard'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetoxModeSection(
    BuildContext context,
    AuraProvider provider,
    AuraPalette aura,
  ) {
    final dm = provider.detoxMode;
    final isActive = dm.status == DetoxStatus.active;
    final isPaused = dm.status == DetoxStatus.paused;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.shield_rounded, size: 20, color: aura.primaryAccent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Detox Mode Summary',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const DetoxStatisticsScreen(),
                ),
              ),
              child: const Text('Statistics'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isActive
                          ? Icons.verified_user_rounded
                          : Icons.shield_outlined,
                      size: 18,
                      color: isActive ? aura.googleBadge : aura.primaryAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Focus Goal: ${dm.currentFocusGoal}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (isActive ? aura.googleBadge : aura.primaryAccent)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        dm.status.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isActive ? aura.googleBadge : aura.primaryAccent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _MiniStatTile(
                      label: 'Detox Status',
                      value: dm.status.label,
                    ),
                    _MiniStatTile(
                      label: 'Time Remaining',
                      value: dm.status == DetoxStatus.inactive
                          ? '${dm.configuredMinutes}:00'
                          : dm.formattedRemaining,
                    ),
                    _MiniStatTile(
                      label: 'Blocked Apps',
                      value: '${dm.blockedApps.length}',
                    ),
                    _MiniStatTile(
                      label: 'Blocked Websites',
                      value: '${dm.blockedWebsites.length}',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (isActive)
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
                      icon: const Icon(Icons.block_rounded, size: 18),
                      label: const Text('Configure Block List'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        if (isPaused) {
                          provider.resumeDetoxSession();
                        } else {
                          provider.startDetoxSession();
                        }
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Resume Existing Session'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const DetoxStatisticsScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.bar_chart_rounded, size: 16),
                      label: const Text('View Detox Statistics'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMorningBriefingSummaryCard(
    BuildContext context,
    AuraProvider provider,
    AuraPalette aura,
  ) {
    final cfg = provider.briefingConfig;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.wb_sunny_rounded, size: 20, color: aura.primaryAccent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Morning Briefing Summary',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: onJumpToAlarm,
              child: const Text('Configure'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Wake-up ${cfg.formattedWakeUpTime} · Briefing ${cfg.formattedBriefingTime} · ${cfg.daysSummary}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                SelectableText(
                  provider.currentBriefingText,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(height: 1.45),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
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
                        provider.isSpeaking
                            ? 'Stop Speaking'
                            : 'Speak Briefing',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: onJumpToAlarm,
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: const Text('Morning Briefing Settings'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniStatTile extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: aura.primaryAccent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: aura.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
