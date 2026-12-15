import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/alarm_ring_overlay.dart';
import '../widgets/productivity_assistant_sheet.dart';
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
  int _index = 0;

  void _selectTab(int idx) => setState(() => _index = idx);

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
        onJumpToCalendar: () => _selectTab(2),
        onJumpToFocus: () => _selectTab(5),
        onJumpToAlarm: () => _selectTab(3),
      ),
      TodoScreen(onJumpToFocus: () => _selectTab(5)),
      const CalendarScreen(),
      const AlarmBriefingScreen(),
      AiAssistantScreen(onJumpToFocus: () => _selectTab(5)),
      const FocusHabitsScreen(),
      const SettingsSyncScreen(),
    ];

    const navItems = [
      (icon: Icons.wb_sunny_outlined, active: Icons.wb_sunny_rounded, label: 'My Day'),
      (icon: Icons.checklist_outlined, active: Icons.checklist_rounded, label: 'To-Do'),
      (icon: Icons.calendar_month_outlined, active: Icons.calendar_month_rounded, label: 'Calendar'),
      (icon: Icons.alarm_outlined, active: Icons.alarm_rounded, label: 'Briefing'),
      (icon: Icons.auto_awesome_outlined, active: Icons.auto_awesome_rounded, label: 'AI'),
      (icon: Icons.timer_outlined, active: Icons.timer_rounded, label: 'Focus'),
      (icon: Icons.tune_outlined, active: Icons.tune_rounded, label: 'Sync'),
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
        if (provider.isFocusRunning && _index != 5)
          Positioned(
            right: 18,
            bottom: isTabletOrDesktop ? 24 : 88,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(24),
              color: aura.primaryAccent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => _selectTab(5),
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

        // Floating Koshira Productivity Assistant Quick Command Button
        Positioned(
          left: isExtendedDesktop ? 272 : (isTabletOrDesktop ? 94 : 16),
          bottom: isTabletOrDesktop ? 22 : 84,
          child: Semantics(
            button: true,
            label: 'Open Koshira Productivity Assistant',
            child: FloatingActionButton.small(
              heroTag: 'global_productivity_assistant_fab',
              tooltip: 'Koshira Productivity Assistant',
              onPressed: () => showProductivityAssistantSheet(context),
              child: const Icon(Icons.auto_awesome_rounded),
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
