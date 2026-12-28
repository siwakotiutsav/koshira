import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/weather_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/account_profile_sheet.dart';
import '../widgets/shared_widgets.dart';
import '../widgets/sync_onboarding_banner.dart';
import 'product_tour_screen.dart';
import 'reminders_screen.dart';
import 'todo_wizard_screen.dart';
import 'updates_screen.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback? onJumpToTodo;
  final VoidCallback onJumpToCalendar;
  final VoidCallback onJumpToFocus;
  final VoidCallback onJumpToAlarm;
  final VoidCallback? onJumpToSettings;

  const DashboardScreen({
    super.key,
    this.onJumpToTodo,
    required this.onJumpToCalendar,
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

  Color _sourceColor(TaskSource source, AuraProvider provider, AuraPalette aura) {
    final c = provider.calendarColors;
    return switch (source) {
      TaskSource.google => Color(c.googleColor),
      TaskSource.outlook => Color(c.outlookColor),
      TaskSource.local => Color(c.localColor),
    };
  }

  Future<void> _showCitySearchDialog(BuildContext context) async {
    final controller = TextEditingController();
    List<CitySearchResult> results = [];
    bool searching = false;

    await showDialog<void>(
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
                  ...results.map(
                    (r) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.location_on_outlined),
                      title: Text(r.displayLabel),
                      onTap: () {
                        context.read<AuraProvider>().refreshWeather(
                              city: r.displayLabel,
                              latitude: r.latitude,
                              longitude: r.longitude,
                            );
                        Navigator.pop(ctx);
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

  void _showMorningBriefingDialog(
    BuildContext context,
    AuraProvider provider,
  ) {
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
            label: Text(provider.isSpeaking ? 'Stop' : 'Speak'),
          ),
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
    final completedToday = todayTodos.where((t) => t.isCompleted).length;
    final syncedCalendarTodos = provider.calendarSyncedTodos;
    final now = DateTime.now();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          await provider.refreshWeather();
          await provider.syncCalendars();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
          children: [
            // Update Banner when a new GitHub Release is available
            if (provider.shouldShowUpdatePrompt &&
                provider.availableUpdate != null) ...[
              Card(
                color: aura.primaryAccent.withValues(alpha: 0.14),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.system_update_alt_rounded,
                            color: aura.primaryAccent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Koshira v${provider.availableUpdate!.latestVersion} is available',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilledButton.tonal(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const UpdatesScreen(),
                              ),
                            ),
                            child: const Text('View Update'),
                          ),
                          TextButton(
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
              const SizedBox(height: 16),
            ],

            // =================================================================
            // 1. TODAY'S OVERVIEW
            // =================================================================
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('EEEE, MMMM d').format(now).toUpperCase(),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              letterSpacing: 1.1,
                              color: aura.primaryAccent,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Today's Overview",
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Reminders & Notification Center',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RemindersScreen()),
                  ),
                  icon: Badge(
                    isLabelVisible: provider.activeReminders.isNotEmpty,
                    label: Text('${provider.activeReminders.length}'),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                ),
                const SizedBox(width: 2),
                IconButton(
                  tooltip: 'Device & Local Sync',
                  onPressed: () => showAccountProfileSheet(context),
                  icon: Icon(
                    (provider.lanSyncConfig.pairedDevices.isNotEmpty ||
                            provider.fileSyncConfig.isConfigured)
                        ? Icons.sync_lock_rounded
                        : Icons.devices_outlined,
                    color: (provider.lanSyncConfig.pairedDevices.isNotEmpty ||
                            provider.fileSyncConfig.isConfigured)
                        ? aura.primaryAccent
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Cohesive Purple Hero Overview Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: aura.heroGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: aura.primaryAccent.withValues(alpha: 0.28),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                                  .headlineSmall
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => _showCitySearchDialog(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _weatherIcon(weather.weatherCode),
                                      color: Colors.white,
                                      size: 15,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        '${weather.displayTemp(useF).round()}$unit · ${weather.condition} · ${weather.city}',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 58,
                        height: 58,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CircularProgressIndicator(
                              value: provider.todayCompletionRatio,
                              strokeWidth: 5.5,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.22),
                              valueColor:
                                  const AlwaysStoppedAnimation(Colors.white),
                            ),
                            Center(
                              child: Text(
                                '${(provider.todayCompletionRatio * 100).round()}%',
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _HeroStatPill(
                          label: 'Tasks',
                          value: '$completedToday/${todayTodos.length}',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _HeroStatPill(
                          label: 'Meetings',
                          value: '${todayEvents.length}',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _HeroStatPill(
                          label: 'Research',
                          value: '${provider.focusMinutesToday}m',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF3B0764),
                        ),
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
                              : Icons.play_arrow_rounded,
                          size: 18,
                        ),
                        label: Text(
                          provider.isSpeaking
                              ? 'Stop'
                              : 'Speak Morning Briefing',
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                        ),
                        onPressed: () =>
                            _showMorningBriefingDialog(context, provider),
                        icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                        label: const Text('Read'),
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
                              ? provider.alarms
                                  .firstWhere((a) => a.enabled)
                                  .formattedTime
                              : 'Alarms',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Morning Briefing Card with Instant Play Button + Live Weather Tip
            _buildMorningBriefingSummaryCard(context, provider, aura),

            if (!provider.syncOnboardingPrefs.dismissed) ...[
              const SizedBox(height: 12),
              SyncOnboardingBanner(
                compact: true,
                onOpenSyncSettings: onJumpToSettings,
              ),
            ],

            const SizedBox(height: 12),

            // Quick-Add Bar
            QuickAddTaskBar(
              onOpenWizard: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TodoWizardScreen()),
              ),
            ),

            const SizedBox(height: 24),

            // =================================================================
            // 2. UPCOMING TASKS
            // =================================================================
            _DashboardSectionHeader(
              icon: Icons.checklist_rounded,
              title: 'Upcoming Tasks',
              subtitle: '$completedToday/${todayTodos.length} completed today',
              actionLabel: onJumpToTodo != null ? 'All Tasks' : null,
              onAction: onJumpToTodo,
            ),
            const SizedBox(height: 10),
            if (todayTodos.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            color: aura.primaryAccent,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Your workspace is clean and ready',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Add a task with Quick Add above, build a guided plan with the Smart To-Do Wizard, or replay the Product Tour.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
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

            const SizedBox(height: 24),

            // =================================================================
            // 3. CALENDAR OVERVIEW
            // =================================================================
            _DashboardSectionHeader(
              icon: Icons.calendar_month_rounded,
              title: 'Calendar Overview',
              subtitle:
                  '${todayEvents.length} ${todayEvents.length == 1 ? 'event' : 'events'} scheduled today',
              actionLabel: 'Full Calendar',
              onAction: onJumpToCalendar,
            ),
            const SizedBox(height: 10),
            if (todayEvents.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.event_available_rounded,
                        color: aura.primaryAccent.withValues(alpha: 0.75),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'No calendar events today. Connect Google or Outlook Calendar or add an event.',
                          style: Theme.of(context).textTheme.bodySmall,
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
              ...todayEvents.map((evt) {
                final accent = _sourceColor(evt.source, provider, aura);
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 4,
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(20),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 72,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        DateFormat('h:mm a')
                                            .format(evt.startTime),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        DateFormat('h:mm a')
                                            .format(evt.endTime),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        evt.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              decoration: evt.isCompleted
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                            ),
                                      ),
                                      if (evt.location.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          evt.location,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                SourceBadge(source: evt.source, compact: true),
                                Checkbox(
                                  value: evt.isCompleted,
                                  onChanged: (_) => provider
                                      .toggleCalendarEventCompleted(evt.id),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),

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

            const SizedBox(height: 24),

            // =================================================================
            // 4. HABITS (Research Mode & Detox Mode now live in the Focus tab)
            // =================================================================
            _DashboardSectionHeader(
              icon: Icons.local_fire_department_rounded,
              iconColor: aura.warmHighlight,
              title: 'Habits',
              subtitle: provider.habits.isEmpty
                  ? 'Daily streaks & consistency'
                  : 'Top streak: ${provider.topHabitStreak} days',
              actionLabel: 'Manage',
              onAction: onJumpToFocus,
            ),
            const SizedBox(height: 10),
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
                      Expanded(
                        child: Text(
                          'No habits tracked yet. Add a daily habit to start your streak.',
                          style: Theme.of(context).textTheme.bodySmall,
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: provider.habits.map((h) {
                      final done = h.isDoneOn(now);
                      final streak = h.currentStreak(now);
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
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMorningBriefingSummaryCard(
    BuildContext context,
    AuraProvider provider,
    AuraPalette aura,
  ) {
    final cfg = provider.briefingConfig;
    final weather = provider.weather;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.wb_sunny_rounded,
                  color: aura.primaryAccent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Morning Briefing · Weather & Tasks',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          '${cfg.formattedBriefingTime} · ${weather.displayTemp(provider.useFahrenheit).round()}${provider.useFahrenheit ? '°F' : '°C'} ${weather.condition} · ${provider.myDayTodos.where((t) => !t.isCompleted).length} open tasks',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    key: const ValueKey('morning_briefing_speak_toggle'),
                    onPressed: () {
                      if (provider.isSpeaking) {
                        provider.stopSpeaking();
                      } else {
                        provider.speakMorningBriefing(
                          userExplicitlyPressedPlay: true,
                        );
                      }
                    },
                    icon: Icon(
                      provider.isSpeaking
                          ? Icons.stop_rounded
                          : Icons.volume_up_rounded,
                      size: 18,
                    ),
                    label: Text(provider.isSpeaking ? 'Stop' : 'Speak'),
                  ),
                ],
              ),
              if (provider.briefingAudioNotice != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.notifications_paused_outlined,
                      size: 15,
                      color: aura.primaryAccent,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        provider.briefingAudioNotice!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              // Clean Weather + Tasks Morning Briefing text preview
              Text(
                '${weather.weatherAwareTip}\n${provider.myDayTodos.where((t) => !t.isCompleted).isEmpty ? 'No tasks scheduled for today yet.' : 'Today: ${provider.myDayTodos.where((t) => !t.isCompleted).take(3).map((t) => t.title).join(' · ')}'}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
              ),
              const SizedBox(height: 10),
              // Task-only actionable chips (zero Focus session suggestions!)
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.checklist_rounded, size: 16),
                    label: const Text('View Today\'s Tasks'),
                    onPressed: onJumpToTodo,
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.event_repeat_rounded, size: 16),
                    label: Text(
                      provider.overdueTodos.isEmpty
                          ? 'Reschedule Overdue'
                          : 'Reschedule Overdue (${provider.overdueTodos.length})',
                    ),
                    onPressed: () async {
                      final moved = await provider.rescheduleOverdueTasksToToday();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              moved > 0
                                  ? 'Moved $moved overdue ${moved == 1 ? 'task' : 'tasks'} to Today.'
                                  : 'No overdue tasks to reschedule.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            if (provider.lastSpeechError != null) ...[
              const SizedBox(height: 8),
              Text(
                provider.lastSpeechError!.message,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.orangeAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DashboardSectionHeader extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _DashboardSectionHeader({
    required this.icon,
    this.iconColor,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: (iconColor ?? aura.primaryAccent).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: iconColor ?? aura.primaryAccent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  final String label;
  final String value;

  const _HeroStatPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
