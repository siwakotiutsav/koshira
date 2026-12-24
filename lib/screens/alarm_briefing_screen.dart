import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

class AlarmBriefingScreen extends StatefulWidget {
  const AlarmBriefingScreen({super.key});

  @override
  State<AlarmBriefingScreen> createState() => _AlarmBriefingScreenState();
}

class _AlarmBriefingScreenState extends State<AlarmBriefingScreen> {
  late Timer _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  Future<void> _showAlarmEditor({AlarmModel? existing}) async {
    final labelCtrl = TextEditingController(
      text: existing?.label ?? 'Good Morning Briefing',
    );
    TimeOfDay pickedTime = existing != null
        ? TimeOfDay(hour: existing.hour, minute: existing.minute)
        : const TimeOfDay(hour: 7, minute: 0);
    final selectedDays = Set<int>.from(existing?.weekdays ?? [1, 2, 3, 4, 5]);
    bool showBriefing = existing?.showMorningBriefing ?? true;
    bool fadeIn = existing?.gradualFadeIn ?? true;
    WakeChallengeType challenge =
        existing?.challengeType ?? WakeChallengeType.mathPuzzle;

    const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'New Smart Alarm' : 'Edit Alarm'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: pickedTime,
                      );
                      if (t != null) setState(() => pickedTime = t);
                    },
                    icon: const Icon(Icons.access_time_rounded),
                    label: Text(
                      pickedTime.format(ctx),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(labelText: 'Alarm Label'),
                ),
                const SizedBox(height: 12),
                const Text('Repeat Days'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: List.generate(7, (idx) {
                    final day = idx + 1;
                    final active = selectedDays.contains(day);
                    return FilterChip(
                      label: Text(dayLabels[idx]),
                      selected: active,
                      showCheckmark: false,
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            selectedDays.add(day);
                          } else {
                            selectedDays.remove(day);
                          }
                        });
                      },
                    );
                  }),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<WakeChallengeType>(
                  initialValue: challenge,
                  decoration:
                      const InputDecoration(labelText: 'Wake-Up Challenge'),
                  items: WakeChallengeType.values
                      .map((c) => DropdownMenuItem(
                            value: c,
                            child: Text(c.label),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => challenge = v);
                  },
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: showBriefing,
                  onChanged: (v) => setState(() => showBriefing = v),
                  title: const Text('Deliver Morning Briefing Notification'),
                  subtitle: const Text('Live weather and today\'s to-do list only'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: fadeIn,
                  onChanged: (v) => setState(() => fadeIn = v),
                  title: const Text('Gentle Sunrise Fade-In'),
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
              child: const Text('Save Alarm'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      final alarm = AlarmModel(
        id: existing?.id ?? const Uuid().v4(),
        label: labelCtrl.text.trim().isEmpty
            ? 'Morning Alarm'
            : labelCtrl.text.trim(),
        hour: pickedTime.hour,
        minute: pickedTime.minute,
        enabled: true,
        weekdays: selectedDays.toList()..sort(),
        showMorningBriefing: showBriefing,
        gradualFadeIn: fadeIn,
        challengeType: challenge,
      );
      await context.read<AuraProvider>().saveAlarm(alarm);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final cfg = provider.briefingConfig;

    return Scaffold(
      appBar: AppBar(title: const Text('Morning Briefing & Alarms')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'alarm_new_fab',
        onPressed: () => _showAlarmEditor(),
        icon: const Icon(Icons.add_alarm_rounded),
        label: const Text('New Alarm'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
        children: [
          // Live Purple Clock Hero
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(
                colors: aura.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              children: [
                Text(
                  DateFormat('EEEE, MMMM d').format(_now),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  DateFormat('h:mm:ss a').format(_now),
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 16),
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
                      onPressed: () async {
                        await provider.sendMorningBriefingNotificationNow();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Morning Briefing notification sent!',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.notifications_active_rounded),
                      label: const Text('Send Briefing Notification'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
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
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                      onPressed: () {
                        final target = provider.alarms.isNotEmpty
                            ? provider.alarms.first
                            : const AlarmModel(
                                id: 'sim',
                                label: 'Simulated Morning Alarm',
                                hour: 7,
                                minute: 0,
                              );
                        provider.triggerAlarm(target);
                      },
                      icon: const Icon(Icons.notifications_active_rounded,
                          size: 18),
                      label: const Text('Simulate Wake-Up Alarm'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          Text('Your Alarms', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          if (provider.alarms.isEmpty)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.alarm_add_rounded,
                      size: 40,
                      color: aura.primaryAccent.withValues(alpha: 0.65),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No alarms scheduled yet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add a morning alarm to wake up with your personalized Morning Briefing notification.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => _showAlarmEditor(),
                      icon: const Icon(Icons.add_alarm_rounded, size: 18),
                      label: const Text('Create Morning Alarm'),
                    ),
                  ],
                ),
              ),
            )
          else
            ...provider.alarms.map((alarm) {
            const names = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
            final repeatText = alarm.weekdays.length == 7
                ? 'Every day'
                : alarm.weekdays.isEmpty
                    ? 'Once'
                    : alarm.weekdays.map((d) => names[d]).join(', ');
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                onTap: () => _showAlarmEditor(existing: alarm),
                title: Row(
                  children: [
                    Text(
                      alarm.formattedTime,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(width: 10),
                    if (alarm.showMorningBriefing)
                      Icon(
                        Icons.wb_sunny_rounded,
                        size: 18,
                        color: aura.primaryAccent,
                      ),
                  ],
                ),
                subtitle: Text(
                  '${alarm.label} · $repeatText · ${alarm.challengeType.label}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: alarm.enabled,
                      onChanged: (_) => provider.toggleAlarm(alarm.id),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 20),
                      onPressed: () => provider.deleteAlarm(alarm.id),
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 20),

          Text(
            'Morning Briefing Notification',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: cfg.enabled,
                    onChanged: (v) => provider.updateBriefingConfig(
                      cfg.copyWith(enabled: v),
                    ),
                    title: const Text('Enable Morning Briefing Notification'),
                    subtitle: Text(
                      'Wake-up ${cfg.formattedWakeUpTime} · Briefing ${cfg.formattedBriefingTime} · ${cfg.daysSummary}',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: cfg.wakeUpHour,
                              minute: cfg.wakeUpMinute,
                            ),
                          );
                          if (t != null) {
                            await provider.updateBriefingConfig(
                              cfg.copyWith(
                                wakeUpHour: t.hour,
                                wakeUpMinute: t.minute,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.alarm_rounded, size: 18),
                        label: Text('Wake-Up: ${cfg.formattedWakeUpTime}'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: cfg.briefingHour,
                              minute: cfg.briefingMinute,
                            ),
                          );
                          if (t != null) {
                            await provider.updateBriefingConfig(
                              cfg.copyWith(
                                briefingHour: t.hour,
                                briefingMinute: t.minute,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.notifications_outlined, size: 18),
                        label: Text('Briefing: ${cfg.formattedBriefingTime}'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Days of Operation',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: List.generate(7, (idx) {
                      const dayChars = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                      final dayNum = idx + 1;
                      final active = cfg.daysOfOperation.contains(dayNum);
                      return FilterChip(
                        label: Text(dayChars[idx]),
                        selected: active,
                        showCheckmark: false,
                        onSelected: (v) {
                          final updated = Set<int>.from(cfg.daysOfOperation);
                          if (v) {
                            updated.add(dayNum);
                          } else if (updated.length > 1) {
                            updated.remove(dayNum);
                          }
                          provider.updateBriefingConfig(
                            cfg.copyWith(
                              daysOfOperation: updated.toList()..sort(),
                            ),
                          );
                        },
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: cfg.greetingName == 'there' ? '' : cfg.greetingName,
                    decoration: const InputDecoration(
                      labelText: 'Your Name (for "Good morning, ...")',
                      hintText: 'e.g., Utsav',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    onChanged: (v) => provider.updateBriefingConfig(
                      cfg.copyWith(
                        greetingName: v.trim().isEmpty ? 'there' : v.trim(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: cfg.includeWeather,
                    onChanged: (v) => provider.updateBriefingConfig(
                      cfg.copyWith(includeWeather: v),
                    ),
                    title: const Text('Today\'s live weather'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: cfg.includeTodos,
                    onChanged: (v) => provider.updateBriefingConfig(
                      cfg.copyWith(includeTodos: v),
                    ),
                    title: const Text('Today\'s to-do list & tasks'),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Morning Briefing strictly covers live weather and today\'s tasks (no focus suggestions) and skips audio automatically during Quiet Hours or Silent/DND.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: aura.glassBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.wb_sunny_rounded,
                                size: 16, color: aura.primaryAccent),
                            const SizedBox(width: 6),
                            Text(
                              'Morning Briefing Preview',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(color: aura.primaryAccent),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          provider.currentBriefingText,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
