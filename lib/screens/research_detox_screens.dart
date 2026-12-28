import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/device_bridge.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Quick dialog to create a new Research Task tagged to the active research project.
Future<void> showCreateResearchTaskDialog(BuildContext context) async {
  final ctrl = TextEditingController();
  TaskPriority priority = TaskPriority.high;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Create Research Task'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Research Task Title',
                hintText: 'e.g., Literature review for Section 2',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TaskPriority>(
              initialValue: priority,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Priority'),
              items: TaskPriority.values
                  .map(
                    (p) => DropdownMenuItem(value: p, child: Text(p.label)),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => priority = v);
              },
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
            child: const Text('Create Task'),
          ),
        ],
      ),
    ),
  );

  if (ok == true && ctrl.text.trim().isNotEmpty && context.mounted) {
    await context.read<AuraProvider>().createResearchTask(
          ctrl.text.trim(),
          priority: priority,
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Research task created: "${ctrl.text.trim()}"')),
      );
    }
  }
}

/// Full Research Mode Dashboard opened from the Home page Research Mode card.
class ResearchDashboardScreen extends StatelessWidget {
  final VoidCallback? onJumpToFocus;

  const ResearchDashboardScreen({super.key, this.onJumpToFocus});

  Future<void> _editProjectDialog(
    BuildContext context,
    String currentProject,
  ) async {
    final ctrl = TextEditingController(
      text: currentProject == 'Not set' ? '' : currentProject,
    );
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Current Research Project'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Project Name',
            hintText: 'e.g., Quantum Optics Paper, Thesis Chapter 3',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != null && context.mounted) {
      await context.read<AuraProvider>().setResearchProject(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final rm = provider.researchMode;
    final tasks = provider.researchTasks;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Research Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Set Research Project',
            onPressed: () => _editProjectDialog(context, rm.currentProject),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CURRENT RESEARCH PROJECT',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        rm.currentProject,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(color: Colors.white),
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: () =>
                          _editProjectDialog(context, rm.currentProject),
                      child: const Text('Change'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _HeroMetric('Today', '${provider.researchFocusMinutesToday} min'),
                    _HeroMetric('This Week', '${provider.researchFocusMinutesThisWeek} min'),
                    _HeroMetric('Remaining', '${tasks.length} tasks'),
                    _HeroMetric('Streak', '${rm.researchStreakDays} days'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () async {
                  await provider.startResearchFocusSession();
                  if (context.mounted) Navigator.pop(context);
                  onJumpToFocus?.call();
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Start Research Session'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => showCreateResearchTaskDialog(context),
                icon: const Icon(Icons.add_task_rounded, size: 18),
                label: const Text('Create Research Task'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await provider.continuePreviousResearchSession();
                  if (context.mounted) Navigator.pop(context);
                  onJumpToFocus?.call();
                },
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: const Text('Continue Previous Session'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Research Tasks (${tasks.length})',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (tasks.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No research tasks yet. Tap "Create Research Task" to add milestones for your active research project.',
                ),
              ),
            )
          else
            ...tasks.map(
              (t) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: IconButton(
                    icon: Icon(
                      t.isCompleted
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: aura.primaryAccent,
                    ),
                    onPressed: () => provider.toggleTodoCompleted(t.id),
                  ),
                  title: Text(t.title),
                  subtitle: Text('${t.priority.label} priority · ${t.notes}'),
                  trailing: IconButton(
                    tooltip: 'Focus on this task',
                    icon: const Icon(Icons.timer_outlined),
                    onPressed: () async {
                      await provider.startResearchFocusSession(task: t);
                      if (context.mounted) Navigator.pop(context);
                      onJumpToFocus?.call();
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens a searchable picker showing real applications installed on the user's
/// device so they can select apps to block in Detox Mode.
Future<List<String>?> showDeviceAppPickerSheet(
  BuildContext context, {
  required List<String> initiallySelected,
  String title = 'Select Device Applications',
}) async {
  final selected = Set<String>.from(initiallySelected);
  final installed = await DeviceBridge.getInstalledDeviceApps();
  if (!context.mounted) return null;

  String query = '';
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final filtered = query.trim().isEmpty
            ? installed
            : installed
                .where((a) =>
                    a.name.toLowerCase().contains(query.toLowerCase()) ||
                    a.category.toLowerCase().contains(query.toLowerCase()))
                .toList();
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.apps_rounded),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$title (${selected.length})',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, selected.toList()),
                      child: const Text('Done'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Search installed apps on your device...',
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => query = v),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final app = filtered[i];
                      final checked = selected.contains(app.name);
                      return CheckboxListTile(
                        value: checked,
                        title: Text(app.name),
                        subtitle: Text(app.category),
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              selected.add(app.name);
                            } else {
                              selected.remove(app.name);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Dialog to configure Detox Mode block list (device app picker, manual websites,
/// Soft/Hard block enforcement mode, focus goal & duration).
Future<void> showConfigureDetoxBlockListDialog(BuildContext context) async {
  final provider = context.read<AuraProvider>();
  if (provider.isDetoxHardLocked) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Hard Lock rules cannot be edited during your scheduled window (${provider.detoxHardLockRemainingLabel}).',
        ),
      ),
    );
    return;
  }
  final dm = provider.detoxMode;
  bool allowlistMode = dm.allowlistMode;
  final allowedApps = List<String>.from(dm.allowedApps);
  final apps = List<String>.from(dm.blockedApps);
  final sites = List<String>.from(dm.blockedWebsites);
  final appCtrl = TextEditingController();
  final siteCtrl = TextEditingController();
  final goalCtrl = TextEditingController(text: dm.currentFocusGoal);
  int duration = dm.configuredMinutes;
  DetoxBlockMode blockMode = dm.blockMode;

  const suggestedSites = ['youtube.com', 'reddit.com', 'x.com', 'instagram.com', 'twitch.tv'];

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Configure Detox Hard Lock Rules'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: goalCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Current Focus Goal',
                    hintText: 'e.g., Finish manuscript draft',
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: allowlistMode,
                  onChanged: (v) => setState(() => allowlistMode = v),
                  title: const Text('Allowlist-Based Hard Lock'),
                  subtitle: const Text(
                    'Pick allowed apps — every other app on the device is locked.',
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Enforcement Mode',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                SegmentedButton<DetoxBlockMode>(
                  segments: const [
                    ButtonSegment(
                      value: DetoxBlockMode.softBlock,
                      icon: Icon(Icons.timer_10_rounded, size: 16),
                      label: Text('Soft Block'),
                    ),
                    ButtonSegment(
                      value: DetoxBlockMode.hardBlock,
                      icon: Icon(Icons.lock_rounded, size: 16),
                      label: Text('Hard Lock'),
                    ),
                  ],
                  selected: {blockMode},
                  onSelectionChanged: (s) => setState(() => blockMode = s.first),
                ),
                const SizedBox(height: 4),
                Text(
                  blockMode.subtitle,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Text('Session Duration: $duration min'),
                Slider(
                  value: duration.toDouble().clamp(15, 180),
                  min: 15,
                  max: 180,
                  divisions: 11,
                  label: '$duration min',
                  onChanged: (v) => setState(() => duration = v.round()),
                ),
                const Divider(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        allowlistMode
                            ? 'Allowed Applications (All Others Locked)'
                            : 'Blocked Applications',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final targetList = allowlistMode ? allowedApps : apps;
                        final picked = await showDeviceAppPickerSheet(
                          ctx,
                          initiallySelected: targetList,
                          title: allowlistMode
                              ? 'Select Allowed Apps'
                              : 'Select Blocked Apps',
                        );
                        if (picked != null) {
                          setState(() {
                            targetList
                              ..clear()
                              ..addAll(picked);
                          });
                        }
                      },
                      icon: const Icon(Icons.apps_rounded, size: 16),
                      label: const Text('Choose from Device'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: appCtrl,
                        decoration: InputDecoration(
                          hintText: allowlistMode
                              ? 'Or type an allowed app name'
                              : 'Or type a blocked app name',
                        ),
                        onSubmitted: (v) {
                          final clean = v.trim();
                          final targetList = allowlistMode ? allowedApps : apps;
                          if (clean.isNotEmpty && !targetList.contains(clean)) {
                            setState(() {
                              targetList.add(clean);
                              appCtrl.clear();
                            });
                          }
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      onPressed: () {
                        final clean = appCtrl.text.trim();
                        final targetList = allowlistMode ? allowedApps : apps;
                        if (clean.isNotEmpty && !targetList.contains(clean)) {
                          setState(() {
                            targetList.add(clean);
                            appCtrl.clear();
                          });
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: (allowlistMode ? allowedApps : apps)
                      .map(
                        (a) => InputChip(
                          label: Text(a),
                          onDeleted: () => setState(() {
                            (allowlistMode ? allowedApps : apps).remove(a);
                          }),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Blocked Websites',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: siteCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Add website (e.g., reddit.com)',
                        ),
                        onSubmitted: (v) {
                          final clean = v.trim();
                          if (clean.isNotEmpty && !sites.contains(clean)) {
                            setState(() {
                              sites.add(clean);
                              siteCtrl.clear();
                            });
                          }
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      onPressed: () {
                        final clean = siteCtrl.text.trim();
                        if (clean.isNotEmpty && !sites.contains(clean)) {
                          setState(() {
                            sites.add(clean);
                            siteCtrl.clear();
                          });
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    ...sites.map(
                      (s) => InputChip(
                        label: Text(s),
                        onDeleted: () => setState(() => sites.remove(s)),
                      ),
                    ),
                    ...suggestedSites
                        .where((s) => !sites.contains(s))
                        .map(
                          (s) => ActionChip(
                            label: Text('+ $s', style: const TextStyle(fontSize: 11)),
                            onPressed: () => setState(() => sites.add(s)),
                          ),
                        ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save Block List'),
          ),
        ],
      ),
    ),
  );

  if (saved == true && context.mounted) {
    await provider.updateDetoxConfig(
      allowlistMode: allowlistMode,
      allowedApps: allowedApps,
      blockedApps: apps,
      blockedWebsites: sites,
      focusGoal: goalCtrl.text.trim().isEmpty
          ? 'Distraction-free focus'
          : goalCtrl.text.trim(),
      durationMinutes: duration,
      blockMode: blockMode,
    );
  }
}

/// Full Detox Statistics & Session Control Screen.
class DetoxStatisticsScreen extends StatelessWidget {
  const DetoxStatisticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final dm = provider.detoxMode;
    final isLocked = provider.isDetoxHardLocked;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detox Statistics'),
        actions: [
          if (!isLocked)
            IconButton(
              tooltip: 'Configure Block List',
              onPressed: () => showConfigureDetoxBlockListDialog(context),
              icon: const Icon(Icons.shield_outlined),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DETOX STATUS · ${dm.status.label.toUpperCase()}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  dm.status == DetoxStatus.inactive
                      ? '${dm.configuredMinutes}:00 ready'
                      : '${dm.formattedRemaining} remaining',
                  style: Theme.of(context)
                      .textTheme
                      .headlineMedium
                      ?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  'Focus Goal: ${dm.currentFocusGoal}',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _HeroMetric('Completed', '${dm.totalCompletedSessions} sessions'),
                    _HeroMetric('Detox Time', '${dm.totalDetoxMinutes} min'),
                    _HeroMetric('Blocked Apps', '${dm.blockedApps.length}'),
                    _HeroMetric('Blocked Sites', '${dm.blockedWebsites.length}'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isLocked)
                FilledButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.lock_rounded, size: 18),
                  label: Text('Hard Locked (${provider.detoxHardLockRemainingLabel})'),
                )
              else ...[
                if (dm.status == DetoxStatus.active) ...[
                  FilledButton.icon(
                    onPressed: provider.pauseDetoxSession,
                    icon: const Icon(Icons.pause_rounded, size: 18),
                    label: const Text('Pause Detox'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => provider.stopDetoxSession(completed: true),
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('Finish Session'),
                  ),
                ] else if (dm.status == DetoxStatus.paused) ...[
                  FilledButton.icon(
                    onPressed: provider.resumeDetoxSession,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Resume Existing Session'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => provider.stopDetoxSession(),
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('End Session'),
                  ),
                ] else
                  FilledButton.icon(
                    onPressed: provider.startDetoxSession,
                    icon: const Icon(Icons.shield_rounded, size: 18),
                    label: const Text('Start Detox Session'),
                  ),
                FilledButton.tonalIcon(
                  onPressed: () => showConfigureDetoxBlockListDialog(context),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Configure Block List'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Recent Detox Sessions',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (dm.history.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No completed detox sessions yet. Start a Detox Session from Home to build distraction-free focus history.',
                ),
              ),
            )
          else
            ...dm.history.map(
              (h) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.verified_rounded, color: aura.primaryAccent),
                  title: Text(h.focusGoal),
                  subtitle: Text(
                    '${h.durationMinutes} min · ${h.blockedAppsCount} apps & ${h.blockedWebsitesCount} sites blocked',
                  ),
                  trailing: Text(
                    DateFormat('MMM d · h:mm a').format(h.completedAt),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  final String label;
  final String value;

  const _HeroMetric(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
