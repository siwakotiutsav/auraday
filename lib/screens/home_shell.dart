import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/alarm_ring_overlay.dart';
import '../widgets/draggable_ai_fab.dart';
import 'calendar_screen.dart';
import 'focus_habits_screen.dart';
import 'habits_screen.dart';
import 'settings_sync_screen.dart';
import 'todo_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Default to Tasks (index 1) in the simplified 5-tab navigation:
  // Calendar · Tasks · Habits · Focus · Settings
  int _index = 1;

  void _selectTab(int idx) => setState(() => _index = idx);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTabletOrDesktop = screenWidth >= 680;
    final isExtendedDesktop = screenWidth >= 1120;

    final screens = [
      const CalendarScreen(),
      TodoScreen(
        onJumpToFocus: () => _selectTab(3),
        onJumpToSettings: () => _selectTab(4),
      ),
      const HabitsScreen(),
      const FocusHabitsScreen(),
      const SettingsSyncScreen(),
    ];

    const navItems = [
      (
        icon: Icons.calendar_month_outlined,
        active: Icons.calendar_month_rounded,
        label: 'Calendar',
      ),
      (
        icon: Icons.checklist_outlined,
        active: Icons.checklist_rounded,
        label: 'Tasks',
      ),
      (
        icon: Icons.local_fire_department_outlined,
        active: Icons.local_fire_department_rounded,
        label: 'Habits',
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
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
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
        if (provider.isFocusRunning && _index != 3)
          Positioned(
            left: isExtendedDesktop ? 272 : (isTabletOrDesktop ? 94 : 16),
            bottom: isTabletOrDesktop ? 24 : 88,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(24),
              color: aura.primaryAccent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => _selectTab(3),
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

        // Draggable Floating Purple AI Assistant Button (persists position across launches)
        Positioned.fill(
          child: SafeArea(
            child: DraggableAiAssistantFab(
              onJumpToFocus: () => _selectTab(3),
              onOpenAiSettings: () => _selectTab(4),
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
