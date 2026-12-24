import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/home_widget_bridge.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/alarm_ring_overlay.dart';
import '../widgets/floating_session_bubble.dart';
import 'alarm_briefing_screen.dart';
import 'calendar_screen.dart';
import 'dashboard_screen.dart';
import 'detox_overlay_screen.dart';
import 'focus_fullscreen_screen.dart';
import 'focus_habits_screen.dart';
import 'settings_sync_screen.dart';
import 'todo_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Radical declutter — strictly 4 top-level tabs:
  // 0: Home · 1: Tasks · 2: Focus · 3: Settings
  static const int _tabHome = 0;
  static const int _tabTasks = 1;
  static const int _tabFocus = 2;
  static const int _tabSettings = 3;

  static const _navItems = [
    (
      icon: Icons.home_outlined,
      active: Icons.home_rounded,
      label: 'Home',
    ),
    (
      icon: Icons.checklist_outlined,
      active: Icons.checklist_rounded,
      label: 'Tasks',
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

  int _index = _tabHome;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      DashboardScreen(
        onJumpToTodo: () => _selectTab(_tabTasks),
        onJumpToCalendar: _openFullCalendar,
        onJumpToFocus: () => _selectTab(_tabFocus),
        onJumpToAlarm: _openBriefingAndAlarms,
        onJumpToSettings: () => _selectTab(_tabSettings),
      ),
      TodoScreen(
        onJumpToFocus: () => _selectTab(_tabFocus),
        onJumpToSettings: () => _selectTab(_tabSettings),
      ),
      const FocusHabitsScreen(),
      const SettingsSyncScreen(),
    ];

    HomeWidgetBridge.setHandlers(
      onWidgetAction: (evt) {
        if (!mounted) return;
        context.read<AuraProvider>().processWidgetAction(evt);
      },
      onWidgetDeepAction: _handleWidgetDeepAction,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initial = await HomeWidgetBridge.consumeInitialDeepAction();
      if (initial != null && mounted) {
        _handleWidgetDeepAction(initial);
      }
    });
  }

  @override
  void dispose() {
    HomeWidgetBridge.setHandlers(
      onWidgetAction: null,
      onWidgetDeepAction: null,
    );
    super.dispose();
  }

  void _handleWidgetDeepAction(String action) {
    if (!mounted) return;
    switch (action) {
      case 'quick_add':
      case 'open_tasks':
        _selectTab(_tabTasks);
      case 'open_calendar':
        _openFullCalendar();
      case 'open_focus':
      case 'toggle_focus':
      case 'start_detox':
        _selectTab(_tabFocus);
      default:
        _selectTab(_tabHome);
    }
  }

  void _selectTab(int idx) {
    final safeIdx = idx.clamp(0, _screens.length - 1);
    if (safeIdx == _index) return;
    setState(() => _index = safeIdx);
  }

  void _openFullCalendar() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Calendar')),
          body: const CalendarScreen(),
        ),
      ),
    );
  }

  void _openBriefingAndAlarms() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AlarmBriefingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTabletOrDesktop = screenWidth >= 680;
    final isExtendedDesktop = screenWidth >= 1120;
    final isVeryNarrowMobile = screenWidth < 360;

    final mainBody = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isExtendedDesktop
                ? 1220
                : (isTabletOrDesktop ? 980 : double.infinity),
          ),
          child: IndexedStack(index: _index, children: _screens),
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
                  destinations: _navItems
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
              destinations: _navItems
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

        // Narrow Selector so 1-second timer ticks never rebuild the Shell/NavBar
        Selector<
            AuraProvider,
            ({
              bool hasMinimizedBubble,
              bool isFullscreen,
              String? detoxBlockedTarget,
              AlarmModel? ringingAlarm,
            })>(
          selector: (_, p) => (
            hasMinimizedBubble: p.hasMinimizedSessionBubble,
            isFullscreen: p.isFocusSessionFullscreen,
            detoxBlockedTarget: p.activeDetoxBlockedTarget,
            ringingAlarm: p.ringingAlarm,
          ),
          builder: (context, overlay, _) {
            return Stack(
              children: [
                if (overlay.hasMinimizedBubble)
                  Positioned(
                    right: 18,
                    bottom: isTabletOrDesktop ? 24 : 88,
                    child: FloatingSessionBubble(
                      onOpenFocusTab: () => _selectTab(_tabFocus),
                    ),
                  ),
                if (overlay.isFullscreen)
                  const Positioned.fill(
                    child: FocusFullscreenScreen(),
                  ),
                if (overlay.detoxBlockedTarget != null)
                  Positioned.fill(
                    child: DetoxOverlayScreen(
                      blockedTarget: overlay.detoxBlockedTarget!,
                      onReturnToGoal: () {
                        final p = context.read<AuraProvider>();
                        if (p.isFocusRunning) {
                          p.openFullscreenSession();
                        } else {
                          _selectTab(_tabFocus);
                        }
                      },
                    ),
                  ),
                if (overlay.ringingAlarm != null)
                  Positioned.fill(
                    child: AlarmRingOverlay(alarm: overlay.ringingAlarm!),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
