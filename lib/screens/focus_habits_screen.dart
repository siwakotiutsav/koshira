import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/os_overlay_bridge.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/restricted_settings_helper.dart';
import '../widgets/shared_widgets.dart';
import 'research_detox_screens.dart';

/// Main Productivity Center of Koshira — unified Research Mode and Detox Hard
/// Lock Mode side by side on wide layouts (and cleanly stacked on mobile),
/// plus Statistics & History with accurate elapsed-time tracking.
class FocusHabitsScreen extends StatefulWidget {
  const FocusHabitsScreen({super.key});

  @override
  State<FocusHabitsScreen> createState() => _FocusHabitsScreenState();
}

class _FocusHabitsScreenState extends State<FocusHabitsScreen>
    with WidgetsBindingObserver {
  final _milestoneCtrl = TextEditingController();
  final RestrictedSettingsPermissionTracker _permTracker =
      RestrictedSettingsPermissionTracker();
  bool _hasOverlayPermission = true;
  bool _hasDetoxAccess = true;
  bool _isDeviceAdminActive = false;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _isWindows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    OsOverlayBridge.setOnPermissionsChanged(_handleNativePermissionsChanged);
    _refreshNativePermissions();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isAndroid) {
      _refreshNativePermissions(checkPendingRestricted: true);
    }
  }

  void _handleNativePermissionsChanged(NativeOverlayPermissions perms) {
    if (!mounted) return;
    setState(() {
      _hasOverlayPermission = perms.overlayGranted;
      _hasDetoxAccess = perms.detoxAccessGranted;
      _isDeviceAdminActive = perms.deviceAdminActive;
    });
    final blocked = _permTracker.handleResumePermissions(perms);
    if (blocked != null && mounted) {
      _presentRestrictedHelper(blocked);
    }
  }

  Future<void> _refreshNativePermissions({
    bool checkPendingRestricted = false,
  }) async {
    if (!_isAndroid) return;
    final overlay = await OsOverlayBridge.hasOverlayPermission();
    final detox = await OsOverlayBridge.hasDetoxAccessPermission();
    final admin = await OsOverlayBridge.isDeviceAdminActive();
    if (!mounted) return;
    final perms = NativeOverlayPermissions(
      overlayGranted: overlay,
      detoxAccessGranted: detox,
      deviceAdminActive: admin,
    );
    setState(() {
      _hasOverlayPermission = overlay;
      _hasDetoxAccess = detox;
      _isDeviceAdminActive = admin;
    });
    if (checkPendingRestricted) {
      final blocked = _permTracker.handleResumePermissions(perms);
      if (blocked != null && mounted) {
        _presentRestrictedHelper(blocked);
      }
    }
  }

  Future<void> _requestAndroidPermission(
    AndroidRestrictedPermission perm,
  ) async {
    _permTracker.markPermissionRequested(perm);
    switch (perm) {
      case AndroidRestrictedPermission.overlay:
        await OsOverlayBridge.requestOverlayPermission();
      case AndroidRestrictedPermission.accessibility:
        await OsOverlayBridge.requestAccessibilityPermission();
      case AndroidRestrictedPermission.deviceAdmin:
        await OsOverlayBridge.requestDeviceAdmin();
    }
  }

  void _presentRestrictedHelper(AndroidRestrictedPermission perm) {
    final provider = context.read<AuraProvider>();
    showRestrictedSettingsHelperDialog(
      context,
      permission: perm,
      onRetryPermission: () => _requestAndroidPermission(perm),
      onContinueWithout: perm == AndroidRestrictedPermission.overlay
          ? () => provider.setSkipFloatingOverlay(true)
          : null,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    OsOverlayBridge.setOnPermissionsChanged(null);
    _milestoneCtrl.dispose();
    super.dispose();
  }

  String _formatSeconds(int total) {
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatHourMinute(int hour, int minute) {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final suffix = hour >= 12 ? 'PM' : 'AM';
    final mm = minute.toString().padLeft(2, '0');
    return '$h12:$mm $suffix';
  }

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
            hintText: 'e.g., Read 15 pages, Meditate 10m',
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

  Future<void> _showEditResearchProjectDialog(
    BuildContext context,
    AuraProvider provider,
  ) async {
    final rm = provider.researchMode;
    final projCtrl = TextEditingController(
      text: rm.currentProject == 'Not set' ? '' : rm.currentProject,
    );
    final goalCtrl = TextEditingController(text: rm.currentGoal);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Research Project & Goal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: projCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Current Project',
                hintText: 'e.g., Quantum Optics Paper',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: goalCtrl,
              decoration: const InputDecoration(
                labelText: 'Session Goal',
                hintText: 'e.g., Complete literature synthesis section',
              ),
            ),
          ],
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
    );
    if (saved == true && context.mounted) {
      await provider.setResearchProject(projCtrl.text);
      await provider.setResearchGoal(goalCtrl.text);
    }
  }

  Future<void> _pickScheduleTime({
    required BuildContext context,
    required AuraProvider provider,
    required bool isStart,
  }) async {
    if (provider.isDetoxHardLocked) return;
    final dm = provider.detoxMode;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: isStart ? dm.scheduleStartHour : dm.scheduleEndHour,
        minute: isStart ? dm.scheduleStartMinute : dm.scheduleEndMinute,
      ),
    );
    if (picked == null || !context.mounted) return;
    await provider.updateDetoxSchedule(
      startHour: isStart ? picked.hour : null,
      startMinute: isStart ? picked.minute : null,
      endHour: isStart ? null : picked.hour,
      endMinute: isStart ? null : picked.minute,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final fs = provider.focusSettings;
    final focusedTask = provider.focusedTask;
    final openTasks = provider.todos.where((t) => !t.isCompleted).toList();
    final aiRec = provider.aiFocusRecommendation;
    final rm = provider.researchMode;
    final dm = provider.detoxMode;
    final researchTasks = provider.researchTasks;
    final progress = provider.focusDurationSeconds == 0
        ? 0.0
        : (1.0 - (provider.focusRemainingSeconds / provider.focusDurationSeconds))
            .clamp(0.0, 1.0);
    final now = DateTime.now();

    final detoxActive = dm.status == DetoxStatus.active;
    final detoxPaused = dm.status == DetoxStatus.paused;
    final isLocked = provider.isDetoxHardLocked;
    final lockRemaining = provider.detoxHardLockRemainingLabel;

    const weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    final researchColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ===================================================================
        // 1. UNIFIED RESEARCH MODE (Timer + Project/Goal + Task + Milestones)
        // ===================================================================
        _FocusSectionHeader(
          icon: Icons.science_rounded,
          title: 'Research Mode',
          subtitle: rm.currentProject != 'Not set'
              ? '${rm.currentProject} · ${rm.currentGoal}'
              : (focusedTask != null
                  ? 'Active task: ${focusedTask.title}'
                  : fs.mode.subtitle),
          color: aura.primaryAccent,
          trailingLabel: 'Edit Project',
          onTrailingTap: () => _showEditResearchProjectDialog(context, provider),
        ),
        const SizedBox(height: 12),

        if (provider.breakReminderPending) ...[
          Card(
            color: aura.googleBadge.withValues(alpha: 0.14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.coffee_rounded, color: aura.googleBadge),
                      const SizedBox(width: 8),
                      Text(
                        'Break Reminder',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(provider.breakReminderMessage),
                  const SizedBox(height: 10),
                  Text(
                    'How was your focus?',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: SessionReflection.values.map((ref) {
                      final picked = provider.lastSessionReflection == ref;
                      return ChoiceChip(
                        label: Text(ref.label),
                        selected: picked,
                        onSelected: (_) =>
                            provider.recordLastSessionReflection(ref),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilledButton.icon(
                        onPressed: () => provider.startAdaptiveBreak(5),
                        icon: const Icon(Icons.coffee_rounded, size: 17),
                        label: const Text('5m Break'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => provider.startAdaptiveBreak(15),
                        icon: const Icon(Icons.self_improvement_rounded,
                            size: 17),
                        label: const Text('15m Break'),
                      ),
                      TextButton(
                        onPressed: provider.dismissBreakReminder,
                        child: const Text('Dismiss'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Primary Unified Research Mode Hero Timer Card
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: aura.heroGradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rm.currentProject == 'Not set'
                              ? 'UNIFIED RESEARCH SESSION'
                              : rm.currentProject.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          focusedTask?.title ?? rm.currentGoal,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Streak ${rm.researchStreakDays}d',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  _DurationChip(
                    label: 'Pomodoro 25m',
                    selected: fs.mode == FocusModeType.pomodoro,
                    onTap: () => provider.setFocusMode(FocusModeType.pomodoro),
                  ),
                  _DurationChip(
                    label: 'Deep Work 50m',
                    selected: fs.mode == FocusModeType.deepWork &&
                        fs.deepWorkMinutes == 50,
                    onTap: () => provider.setFocusMode(
                      FocusModeType.deepWork,
                      deepWorkMinutes: 50,
                    ),
                  ),
                  _DurationChip(
                    label: 'Deep Work 90m',
                    selected: fs.mode == FocusModeType.deepWork &&
                        fs.deepWorkMinutes == 90,
                    onTap: () => provider.setFocusMode(
                      FocusModeType.deepWork,
                      deepWorkMinutes: 90,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 176,
                height: 176,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 170,
                      height: 170,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 9,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        valueColor: const AlwaysStoppedAnimation(Colors.white),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatSeconds(provider.focusRemainingSeconds),
                          style: Theme.of(context)
                              .textTheme
                              .displaySmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          provider.isFocusRunning
                              ? 'Elapsed ${_formatSeconds(provider.focusActualElapsedSeconds)}'
                              : fs.mode.label,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF3B0764),
                    ),
                    onPressed: () {
                      if (provider.isFocusRunning) {
                        provider.openFullscreenSession(isResearch: true);
                      } else {
                        provider.startResearchFocusSession(
                          task: focusedTask,
                          minutes: provider.focusDurationSeconds ~/ 60,
                          openFullscreen: true,
                        );
                      }
                    },
                    icon: Icon(
                      provider.isFocusRunning
                          ? Icons.open_in_full_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      provider.isFocusRunning
                          ? 'Enter Fullscreen'
                          : 'Start Research Session',
                    ),
                  ),
                  if (provider.isFocusRunning) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                      onPressed: provider.toggleFocusTimer,
                      icon: const Icon(Icons.pause_rounded, size: 18),
                      label: const Text('Pause'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                      onPressed: () => provider.completeCurrentFocusBlock(),
                      icon: const Icon(Icons.flag_rounded, size: 18),
                      label: const Text('End & Save'),
                    ),
                  ] else if (rm.lastSessionTaskId != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                      onPressed: () =>
                          provider.continuePreviousResearchSession(),
                      icon: const Icon(Icons.history_rounded, size: 18),
                      label: const Text('Resume Previous'),
                    ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.45),
                      ),
                    ),
                    onPressed: provider.resetFocusTimer,
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: const Text('Reset'),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Unified Task Binding, Milestones & OS Floating Overlay Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 380;
                    final tiles = [
                      _DashboardMetricTile(
                        label: "Today's Research",
                        value: '${provider.researchFocusMinutesToday} min',
                      ),
                      _DashboardMetricTile(
                        label: 'Weekly Research',
                        value: '${provider.researchFocusMinutesThisWeek} min',
                      ),
                      _DashboardMetricTile(
                        label: 'Research Tasks',
                        value: '${researchTasks.length} open',
                      ),
                    ];
                    if (narrow) {
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: tiles
                            .map(
                              (t) => SizedBox(
                                width: (constraints.maxWidth - 8) / 2,
                                child: t,
                              ),
                            )
                            .toList(),
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: tiles[0]),
                        const SizedBox(width: 10),
                        Expanded(child: tiles[1]),
                        const SizedBox(width: 10),
                        Expanded(child: tiles[2]),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: openTasks.any(
                                (t) => t.id == provider.focusedTaskId)
                            ? provider.focusedTaskId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Active Task / Goal (optional)',
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('General Research Session'),
                          ),
                          ...openTasks.map(
                            (t) => DropdownMenuItem<String?>(
                              value: t.id,
                              child: Text(
                                t.title,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (id) {
                          final match = id == null
                              ? null
                              : openTasks.firstWhere((t) => t.id == id);
                          provider.bindTaskToFocus(match);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Create Research Task',
                      onPressed: () => showCreateResearchTaskDialog(context),
                      icon: const Icon(Icons.add_task_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // OS-level Floating Timer Overlay Status / Android 13+/14+ Guided Flow
                if (_isAndroid &&
                    !_hasOverlayPermission &&
                    !provider.skipFloatingOverlay)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: aura.primaryAccent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.picture_in_picture_alt_rounded,
                              color: aura.primaryAccent,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Floating Mini-Window Permission (Android 13+/14+)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '1. If sideloaded from GitHub, tap Open App Info → ⋮ (top right) → Allow restricted settings.\n'
                          '2. Tap Grant Overlay Permission and toggle "Allow display over other apps" for Koshira.\n'
                          '3. Return to Koshira — permission is re-checked automatically on resume.',
                          style: TextStyle(fontSize: 12, height: 1.4),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                await OsOverlayBridge.openAppInfoSettings();
                              },
                              icon: const Icon(Icons.info_outline_rounded,
                                  size: 16),
                              label: const Text('Open App Info'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _requestAndroidPermission(
                                AndroidRestrictedPermission.overlay,
                              ),
                              icon: const Icon(Icons.layers_outlined, size: 16),
                              label: const Text('Grant Overlay Permission'),
                            ),
                            TextButton(
                              onPressed: () => _presentRestrictedHelper(
                                AndroidRestrictedPermission.overlay,
                              ),
                              child: const Text('Restricted Settings Help'),
                            ),
                            TextButton(
                              onPressed: () =>
                                  provider.setSkipFloatingOverlay(true),
                              child: const Text(
                                'Continue without floating timer',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else if (_isAndroid && provider.skipFloatingOverlay)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_active_outlined,
                          size: 16,
                          color: aura.primaryAccent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Running without floating bubble (in-app timer active).',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              provider.setSkipFloatingOverlay(false),
                          child: const Text('Re-enable'),
                        ),
                      ],
                    ),
                  )
                else if (_isWindows || _isAndroid)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.picture_in_picture_alt_rounded,
                          size: 16,
                          color: aura.primaryAccent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _isWindows
                                ? 'Minimizing Koshira shows a draggable always-on-top corner timer over other windows.'
                                : 'Overlay permission granted — minimizing Koshira displays your live floating timer bubble.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Checkable Optional Milestones
                const Divider(height: 18),
                Text(
                  'Optional Milestones (${rm.milestones.where((m) => m.isCompleted).length}/${rm.milestones.length})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _milestoneCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Add milestone (e.g., Literature Review)',
                          isDense: true,
                        ),
                        onSubmitted: (v) async {
                          if (v.trim().isNotEmpty) {
                            await provider.addResearchMilestone(v);
                            _milestoneCtrl.clear();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () async {
                        if (_milestoneCtrl.text.trim().isNotEmpty) {
                          await provider
                              .addResearchMilestone(_milestoneCtrl.text);
                          _milestoneCtrl.clear();
                        }
                      },
                      child: const Text('Add'),
                    ),
                  ],
                ),
                if (rm.milestones.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  ...rm.milestones.map(
                    (m) => CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: m.isCompleted,
                      title: Text(
                        m.title,
                        style: TextStyle(
                          decoration: m.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      secondary: IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16),
                        onPressed: () => provider.deleteResearchMilestone(m.id),
                      ),
                      onChanged: (_) => provider.toggleResearchMilestone(m.id),
                    ),
                  ),
                ],
                if (researchTasks.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Active Research Tasks',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  ...researchTasks.take(4).map(
                        (t) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              t.isCompleted
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: aura.primaryAccent,
                              size: 20,
                            ),
                            onPressed: () => provider.toggleTodoCompleted(t.id),
                          ),
                          title: Text(t.title),
                          trailing: TextButton(
                            onPressed: () => provider.startResearchFocusSession(
                              task: t,
                              openFullscreen: true,
                            ),
                            child: const Text('Start'),
                          ),
                        ),
                      ),
                ],

                const Divider(height: 18),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: fs.autoLinkDetox,
                  onChanged: (v) => provider.updateFocusSettings(
                    fs.copyWith(autoLinkDetox: v),
                  ),
                  title: const Text('Auto-Link to Hard Lock Detox'),
                  subtitle: const Text(
                    'Starting Research Mode automatically locks distractions for the exact same duration',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: fs.suppressNotifications,
                  onChanged: (v) => provider.updateFocusSettings(
                    fs.copyWith(suppressNotifications: v),
                  ),
                  title: const Text('Suppress Notifications During Session'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: fs.enableBreakReminders,
                  onChanged: (v) => provider.updateFocusSettings(
                    fs.copyWith(enableBreakReminders: v),
                  ),
                  title: const Text('Break Reminders'),
                ),
                const Divider(height: 18),
                Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: aura.primaryAccent,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Recommended: ${aiRec.minutes}m ${aiRec.mode.label} · ${aiRec.taskTitle}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await provider.startAiRecommendedFocusSession(
                          autoStart: true,
                        );
                        provider.openFullscreenSession(isResearch: true);
                      },
                      child: const Text('Start'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final detoxColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ===================================================================
        // 2. DETOX MODE — HARD LOCK MODE (Allowlist + Unbreakable Schedule + Anti-Uninstall)
        // ===================================================================
        _FocusSectionHeader(
          icon: Icons.shield_rounded,
          title: 'Detox · Hard Lock Mode',
          subtitle: dm.allowlistMode
              ? 'Allowlist Hard Lock · Only ${dm.allowedApps.length} selected apps allowed'
              : '${dm.blockMode.label} · OS-level blocking with 5s auto-close',
          color: aura.googleBadge,
          trailingLabel: 'Preview Overlay',
          onTrailingTap: () => provider.triggerDetoxBlockOverlay(
            dm.blockedApps.isNotEmpty
                ? dm.blockedApps.first
                : 'Unapproved App',
          ),
        ),
        const SizedBox(height: 12),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isLocked) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.deepOrange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.deepOrange.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.lock_clock_rounded,
                          color: Colors.deepOrange,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hard Lock Active · $lockRemaining',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: Colors.deepOrange,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Disabling Detox, cancelling the session, editing your allowed apps, or changing the schedule are strictly locked until this scheduled window ends.',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                Row(
                  children: [
                    Icon(
                      isLocked
                          ? Icons.lock_rounded
                          : (detoxActive
                              ? Icons.verified_user_rounded
                              : Icons.shield_outlined),
                      size: 20,
                      color: isLocked
                          ? Colors.deepOrange
                          : (detoxActive
                              ? aura.googleBadge
                              : aura.primaryAccent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Active Goal',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          Text(
                            dm.currentFocusGoal,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    _PillBadge(
                      label: isLocked ? 'Hard Locked' : dm.status.label,
                      color: isLocked
                          ? Colors.deepOrange
                          : (detoxActive
                              ? aura.googleBadge
                              : aura.primaryAccent),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _DashboardMetricTile(
                        label: 'Enforcement',
                        value: dm.allowlistMode
                            ? 'Allowlist Hard Lock'
                            : dm.blockMode.label,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DashboardMetricTile(
                        label: 'Active Timer',
                        value: dm.status == DetoxStatus.inactive
                            ? '${dm.configuredMinutes}:00'
                            : dm.formattedRemaining,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _DashboardMetricTile(
                        label: dm.allowlistMode
                            ? 'Allowed Apps'
                            : 'Blocked Apps',
                        value: dm.allowlistMode
                            ? '${dm.allowedApps.length} allowed'
                            : '${dm.blockedApps.length} blocked',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DashboardMetricTile(
                        label: 'Blocked Websites',
                        value: '${dm.blockedWebsites.length}',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: dm.allowlistMode,
                  onChanged: isLocked
                      ? null
                      : (v) => provider.updateDetoxConfig(allowlistMode: v),
                  title: const Text('Allowlist-Based Hard Lock'),
                  subtitle: Text(
                    dm.allowlistMode
                        ? 'Locks EVERY app on the device except your allowed list below.'
                        : 'Block only specific chosen apps & websites.',
                  ),
                ),

                if (dm.allowlistMode) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...dm.allowedApps.map(
                        (app) => Chip(
                          label: Text(app, style: const TextStyle(fontSize: 12)),
                          deleteIcon: isLocked
                              ? null
                              : const Icon(Icons.close_rounded, size: 15),
                          onDeleted: isLocked
                              ? null
                              : () {
                                  final next = List<String>.from(dm.allowedApps)
                                    ..remove(app);
                                  provider.updateDetoxConfig(allowedApps: next);
                                },
                        ),
                      ),
                      if (!isLocked)
                        ActionChip(
                          avatar: const Icon(Icons.apps_rounded, size: 16),
                          label: const Text('Choose Allowed Apps'),
                          onPressed: () async {
                            final picked = await showDeviceAppPickerSheet(
                              context,
                              initiallySelected: dm.allowedApps,
                              title: 'Select Allowed Apps',
                            );
                            if (picked != null && context.mounted) {
                              await provider.updateDetoxConfig(
                                allowedApps: picked,
                              );
                            }
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],

                // Android System-Level Hard Lock + Anti-Uninstall Protection
                if (_isAndroid) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: aura.googleBadge.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: aura.googleBadge.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _isDeviceAdminActive
                                  ? Icons.verified_user_rounded
                                  : Icons.security_rounded,
                              size: 17,
                              color: aura.googleBadge,
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Android Hard Lock & Anti-Uninstall Protection',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '• Overlay: ${_hasOverlayPermission ? "Granted" : "Required"}\n'
                          '• App Blocker (Accessibility / Usage): ${_hasDetoxAccess ? "Active" : "Required"}\n'
                          '• Anti-Uninstall (Device Admin): ${_isDeviceAdminActive ? "Protected" : "Optional — blocks uninstalling Koshira during active Hard Lock"}',
                          style: const TextStyle(fontSize: 12, height: 1.4),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (!_hasOverlayPermission)
                              FilledButton.tonal(
                                onPressed: () => _requestAndroidPermission(
                                  AndroidRestrictedPermission.overlay,
                                ),
                                child: const Text('Grant Overlay'),
                              ),
                            if (!_hasDetoxAccess) ...[
                              FilledButton.tonal(
                                onPressed: () => _requestAndroidPermission(
                                  AndroidRestrictedPermission.accessibility,
                                ),
                                child: const Text('Enable App Blocker'),
                              ),
                              OutlinedButton(
                                onPressed: () => OsOverlayBridge
                                    .requestUsageStatsPermission(),
                                child: const Text('Usage Access'),
                              ),
                            ],
                            if (!_isDeviceAdminActive)
                              OutlinedButton.icon(
                                onPressed: () => _requestAndroidPermission(
                                  AndroidRestrictedPermission.deviceAdmin,
                                ),
                                icon: const Icon(
                                    Icons.admin_panel_settings_outlined,
                                    size: 16),
                                label: const Text('Enable Anti-Uninstall'),
                              ),
                            if (!_hasOverlayPermission ||
                                !_hasDetoxAccess ||
                                !_isDeviceAdminActive)
                              TextButton.icon(
                                onPressed: () => _presentRestrictedHelper(
                                  !_hasDetoxAccess
                                      ? AndroidRestrictedPermission.accessibility
                                      : (!_hasOverlayPermission
                                          ? AndroidRestrictedPermission.overlay
                                          : AndroidRestrictedPermission
                                              .deviceAdmin),
                                ),
                                icon: const Icon(Icons.help_outline_rounded,
                                    size: 16),
                                label: const Text('Restricted Settings Help'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (isLocked)
                      FilledButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.lock_rounded, size: 18),
                        label: Text('Hard Locked ($lockRemaining)'),
                      )
                    else ...[
                      if (detoxActive)
                        FilledButton.icon(
                          onPressed: provider.pauseDetoxSession,
                          icon: const Icon(Icons.pause_rounded, size: 18),
                          label: const Text('Pause Detox'),
                        )
                      else
                        FilledButton.icon(
                          onPressed: provider.startDetoxSession,
                          icon: const Icon(Icons.shield_rounded, size: 18),
                          label: const Text('Start Hard Lock'),
                        ),
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            showConfigureDetoxBlockListDialog(context),
                        icon: const Icon(Icons.tune_rounded, size: 18),
                        label: const Text('Configure Rules'),
                      ),
                      if (detoxPaused)
                        OutlinedButton.icon(
                          onPressed: provider.resumeDetoxSession,
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Resume'),
                        ),
                      if (detoxActive || detoxPaused)
                        TextButton.icon(
                          onPressed: () =>
                              provider.stopDetoxSession(completed: false),
                          icon: const Icon(Icons.stop_rounded, size: 18),
                          label: const Text('End'),
                        ),
                    ],
                  ],
                ),

                const Divider(height: 24),

                // Unbreakable Scheduled Hard Lock Section
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: dm.scheduleEnabled,
                  onChanged: isLocked
                      ? null
                      : (v) => provider.updateDetoxSchedule(
                            scheduleEnabled: v,
                          ),
                  secondary: Icon(
                    isLocked ? Icons.lock_rounded : Icons.schedule_rounded,
                    color: isLocked ? Colors.deepOrange : aura.primaryAccent,
                  ),
                  title: const Text('Scheduled Hard Lock'),
                  subtitle: Text(
                    dm.scheduleEnabled
                        ? '${dm.scheduleWindowLabel}${isLocked ? ' · Hard Locked ($lockRemaining)' : ''}'
                        : 'Unbreakable schedule — locks disabling & allowlist edits until end time',
                  ),
                ),
                if (dm.scheduleEnabled) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(7, (idx) {
                      final day = idx + 1;
                      final selected = dm.scheduleDays.contains(day);
                      return FilterChip(
                        label: Text(weekdayLabels[idx]),
                        selected: selected,
                        onSelected: isLocked
                            ? null
                            : (on) {
                                final next = List<int>.from(dm.scheduleDays);
                                if (on && !next.contains(day)) {
                                  next.add(day);
                                } else if (!on && next.length > 1) {
                                  next.remove(day);
                                }
                                next.sort();
                                provider.updateDetoxSchedule(
                                  scheduleDays: next,
                                );
                              },
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isLocked
                              ? null
                              : () => _pickScheduleTime(
                                    context: context,
                                    provider: provider,
                                    isStart: true,
                                  ),
                          icon: const Icon(Icons.schedule_rounded, size: 16),
                          label: Text(
                            'Start: ${_formatHourMinute(dm.scheduleStartHour, dm.scheduleStartMinute)}',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isLocked
                              ? null
                              : () => _pickScheduleTime(
                                    context: context,
                                    provider: provider,
                                    isStart: false,
                                  ),
                          icon: const Icon(
                            Icons.lock_clock_rounded,
                            size: 16,
                          ),
                          label: Text(
                            'End: ${_formatHourMinute(dm.scheduleEndHour, dm.scheduleEndMinute)}',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isLocked
                        ? 'Hard Lock schedule cannot be cancelled, paused, or edited until this window ends.'
                        : 'Once this scheduled window begins, Hard Lock activates automatically and cannot be disabled or edited until the end time.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
        children: [
          // Page Header
          Text(
            'Focus · Research & Detox',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Unified Research Mode & Hard Lock Detox Mode side by side',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 20),

          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 820) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: researchColumn),
                    const SizedBox(width: 20),
                    Expanded(child: detoxColumn),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  researchColumn,
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Divider(height: 1),
                  ),
                  detoxColumn,
                ],
              );
            },
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1),
          ),

          // ===================================================================
          // 3. STATISTICS (+ Daily Habits)
          // ===================================================================
          _FocusSectionHeader(
            icon: Icons.bar_chart_rounded,
            title: 'Statistics',
            subtitle: provider.peakFocusHoursSummary,
            color: aura.primaryAccent,
            trailingLabel: 'New Habit',
            onTrailingTap: () => _showAddHabitDialog(context),
          ),
          const SizedBox(height: 12),

          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 400;
              final statCards = [
                _StatSummaryCard(
                  icon: Icons.science_rounded,
                  label: 'Research Today',
                  value: '${provider.researchFocusMinutesToday}m',
                  subtitle: '${provider.completedFocusSessionsToday} sessions',
                  color: aura.primaryAccent,
                ),
                _StatSummaryCard(
                  icon: Icons.local_fire_department_rounded,
                  label: 'Research Week',
                  value: '${provider.researchFocusMinutesThisWeek}m',
                  subtitle: '${rm.researchStreakDays}d streak',
                  color: aura.secondaryAccent,
                ),
                _StatSummaryCard(
                  icon: Icons.shield_rounded,
                  label: 'Detox Total',
                  value: '${dm.totalDetoxMinutes}m',
                  subtitle: '${dm.totalCompletedSessions} sessions',
                  color: aura.googleBadge,
                ),
              ];
              if (narrow) {
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: statCards
                      .map(
                        (c) => SizedBox(
                          width: (constraints.maxWidth - 8) / 2,
                          child: c,
                        ),
                      )
                      .toList(),
                );
              }
              return Row(
                children: [
                  Expanded(child: statCards[0]),
                  const SizedBox(width: 10),
                  Expanded(child: statCards[1]),
                  const SizedBox(width: 10),
                  Expanded(child: statCards[2]),
                ],
              );
            },
          ),

          if (provider.habits.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: provider.habits.map((habit) {
                  final doneToday = habit.isDoneOn(now);
                  final streak = habit.currentStreak(now);
                  return ListTile(
                    leading: Icon(
                      iconFromName(habit.iconName),
                      color: doneToday ? aura.primaryAccent : null,
                    ),
                    title: Text(habit.title),
                    subtitle: Text('Streak: $streak days'),
                    trailing: Checkbox(
                      value: doneToday,
                      onChanged: (_) => provider.toggleHabitToday(habit.id),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1),
          ),

          // ===================================================================
          // 4. HISTORY (Research · Detox)
          // ===================================================================
          _FocusSectionHeader(
            icon: Icons.history_rounded,
            title: 'History',
            subtitle: 'Recent Research & Detox sessions',
            color: aura.secondaryAccent,
          ),
          const SizedBox(height: 12),

          if (provider.focusHistory.isEmpty &&
              rm.history.isEmpty &&
              dm.history.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  'Your completed Research and Detox sessions will appear here.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            )
          else ...[
            ...rm.history.take(6).map(
                  (rec) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(
                        Icons.science_rounded,
                        color: aura.secondaryAccent,
                      ),
                      title: Text(rec.projectName),
                      subtitle: Text(
                        'Research · ${rec.formattedDuration}'
                        '${rec.reflection != null ? ' · ${rec.reflection!.label}' : ''}'
                        ' · ${DateFormat('MMM d, h:mm a').format(rec.completedAt)}',
                      ),
                    ),
                  ),
                ),
            ...provider.focusHistory.take(6).map(
                  (rec) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading:
                          Icon(Icons.timer_rounded, color: aura.primaryAccent),
                      title: Text(rec.taskTitle ?? rec.mode.label),
                      subtitle: Text(
                        'Research · ${rec.formattedDuration}'
                        '${rec.reflection != null ? ' · ${rec.reflection!.label}' : ''}'
                        ' · ${DateFormat('MMM d, h:mm a').format(rec.completedAt)}',
                      ),
                    ),
                  ),
                ),
            ...dm.history.take(6).map(
                  (rec) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading:
                          Icon(Icons.shield_rounded, color: aura.googleBadge),
                      title: Text(rec.focusGoal),
                      subtitle: Text(
                        'Detox · ${rec.durationMinutes} min · ${rec.blockedAppsCount} apps · ${DateFormat('MMM d, h:mm a').format(rec.completedAt)}',
                      ),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class _FocusSectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String? trailingLabel;
  final VoidCallback? onTrailingTap;

  const _FocusSectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    this.trailingLabel,
    this.onTrailingTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        if (trailingLabel != null && onTrailingTap != null)
          TextButton(
            onPressed: onTrailingTap,
            child: Text(trailingLabel!),
          ),
      ],
    );
  }
}

class _DurationChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DurationChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFF3B0764) : Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _DashboardMetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _DashboardMetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: aura.primaryAccent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: aura.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _PillBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _StatSummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color color;

  const _StatSummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
