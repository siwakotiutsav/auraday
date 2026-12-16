import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/alarm_ring_overlay.dart';
import 'ai_assistant_screen.dart';
import 'alarm_briefing_screen.dart';
import 'calendar_screen.dart';
import 'dashboard_screen.dart';
import 'focus_habits_screen.dart';
import 'settings_sync_screen.dart';
import 'todo_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Restored familiar v3.0 Home-first layout with clean, simple navigation:
  // My Day (Home) · To-Do · Calendar · AI · Focus · Settings
  // (Morning Briefing & Alarms live cleanly in Settings and on Home;
  //  Research Mode & Detox Mode launch from scrollable Home sections;
  //  zero floating AI button.)
  int _index = 0;

  void _selectTab(int idx) => setState(() => _index = idx);

  void _openBriefingAndAlarms() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AlarmBriefingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTabletOrDesktop = screenWidth >= 680;
    final isExtendedDesktop = screenWidth >= 1120;
    final isVeryNarrowMobile = screenWidth < 420;

    final screens = [
      DashboardScreen(
        onJumpToTodo: () => _selectTab(1),
        onJumpToCalendar: () => _selectTab(2),
        onJumpToAi: () => _selectTab(3),
        onJumpToFocus: () => _selectTab(4),
        onJumpToAlarm: _openBriefingAndAlarms,
        onJumpToSettings: () => _selectTab(5),
      ),
      TodoScreen(
        onJumpToFocus: () => _selectTab(4),
        onJumpToSettings: () => _selectTab(5),
      ),
      const CalendarScreen(),
      AiAssistantScreen(onJumpToFocus: () => _selectTab(4)),
      const FocusHabitsScreen(),
      const SettingsSyncScreen(),
    ];

    const navItems = [
      (
        icon: Icons.wb_sunny_outlined,
        active: Icons.wb_sunny_rounded,
        label: 'My Day',
      ),
      (
        icon: Icons.checklist_outlined,
        active: Icons.checklist_rounded,
        label: 'To-Do',
      ),
      (
        icon: Icons.calendar_month_outlined,
        active: Icons.calendar_month_rounded,
        label: 'Calendar',
      ),
      (
        icon: Icons.auto_awesome_outlined,
        active: Icons.auto_awesome_rounded,
        label: 'AI',
      ),
      (
        icon: Icons.timer_outlined,
        active: Icons.timer_rounded,
        label: 'Focus',
      ),
      (
        icon: Icons.settings_outlined,
        active: Icons.settings_rounded,
        label: 'Settings',
      ),
    ];

    final mainBody = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isTabletOrDesktop ? 1080 : double.infinity,
          ),
          child: IndexedStack(index: _index, children: screens),
        ),
      ),
    );

    return Stack(
      children: [
        if (isTabletOrDesktop)
          Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: _selectTab,
                  extended: isExtendedDesktop,
                  labelType: isExtendedDesktop
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  backgroundColor: aura.cardBackground,
                  indicatorColor: aura.primaryAccent.withValues(alpha: 0.2),
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            Theme.of(context).brightness == Brightness.light
                                ? 'assets/icon/koshira_icon_light.png'
                                : 'assets/icon/koshira_icon.png',
                            width: 38,
                            height: 38,
                          ),
                        ),
                        if (isExtendedDesktop) ...[
                          const SizedBox(width: 10),
                          Text(
                            'Koshira',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(color: aura.primaryAccent),
                          ),
                        ],
                      ],
                    ),
                  ),
                  destinations: navItems
                      .map(
                        (item) => NavigationRailDestination(
                          icon: Icon(item.icon),
                          selectedIcon:
                              Icon(item.active, color: aura.primaryAccent),
                          label: Text(item.label),
                        ),
                      )
                      .toList(),
                ),
                VerticalDivider(width: 1, color: aura.glassBorder),
                Expanded(child: mainBody),
              ],
            ),
          )
        else
          Scaffold(
            body: mainBody,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _selectTab,
              labelBehavior: isVeryNarrowMobile
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              backgroundColor: aura.cardBackground,
              indicatorColor: aura.primaryAccent.withValues(alpha: 0.22),
              destinations: navItems
                  .map(
                    (item) => NavigationDestination(
                      icon: Icon(item.icon),
                      selectedIcon:
                          Icon(item.active, color: aura.primaryAccent),
                      label: item.label,
                    ),
                  )
                  .toList(),
            ),
          ),

        // Floating Mini Focus Timer Pill when running on another tab
        if (provider.isFocusRunning && _index != 4)
          Positioned(
            right: 18,
            bottom: isTabletOrDesktop ? 24 : 88,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(24),
              color: aura.primaryAccent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => _selectTab(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_rounded,
                          color: Colors.white, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        '${(provider.focusRemainingSeconds ~/ 60).toString().padLeft(2, '0')}:'
                        '${(provider.focusRemainingSeconds % 60).toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // Full-Screen Smart Wake-Up Alarm Overlay
        if (provider.ringingAlarm != null)
          Positioned.fill(
            child: AlarmRingOverlay(alarm: provider.ringingAlarm!),
          ),
      ],
    );
  }
}
