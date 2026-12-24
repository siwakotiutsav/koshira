import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Dedicated Fullscreen Unified Research Mode experience.
/// Users can stay immersed with live timer, task/project, goal, and optional
/// checkable milestones, or minimize to the OS-level always-on-top floating timer.
class FocusFullscreenScreen extends StatelessWidget {
  const FocusFullscreenScreen({super.key});

  String _formatSeconds(int total) {
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final rm = provider.researchMode;
    final fs = provider.focusSettings;
    final focusedTask = provider.focusedTask;
    final totalSecs = provider.focusDurationSeconds;
    final remaining = provider.focusRemainingSeconds;
    final progress = totalSecs <= 0 ? 0.0 : (1.0 - (remaining / totalSecs)).clamp(0.0, 1.0);

    return Material(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: aura.heroGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 32),
                children: [
                  // Top Bar: Mode Pill + Minimize to Floating Timer
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.science_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'RESEARCH MODE · ${fs.mode.label.toUpperCase()}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: provider.minimizeFullscreenSession,
                        icon: const Icon(Icons.picture_in_picture_alt_rounded,
                            size: 18),
                        label: const Text('Minimize'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // Unified Research Mode Header (Project / Task + Goal)
                  Text(
                    focusedTask?.title ??
                        (rm.currentProject == 'Not set'
                            ? 'Research Session'
                            : rm.currentProject),
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    provider.isSuppressingNotifications
                        ? 'Goal: ${rm.currentGoal} · Focus Shield Active'
                        : 'Goal: ${rm.currentGoal}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Large Fullscreen Timer Ring
                  Center(
                    child: SizedBox(
                      width: 240,
                      height: 240,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 232,
                            height: 232,
                            child: CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 12,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.2),
                              valueColor:
                                  const AlwaysStoppedAnimation(Colors.white),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _formatSeconds(remaining),
                                style: Theme.of(context)
                                    .textTheme
                                    .displayLarge
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 52,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Elapsed ${_formatSeconds(provider.focusActualElapsedSeconds)} · ${(progress * 100).round()}%',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.84),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Session Progress Bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Primary Controls
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF3B0764),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                        ),
                        onPressed: provider.toggleFocusTimer,
                        icon: Icon(
                          provider.isFocusRunning
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        label: Text(
                          provider.isFocusRunning ? 'Pause' : 'Resume',
                        ),
                      ),
                      if (focusedTask != null && !focusedTask.isCompleted)
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                const Color(0xFF10B981).withValues(alpha: 0.25),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                          ),
                          onPressed: provider.completeFocusedTaskInSession,
                          icon: const Icon(Icons.check_circle_rounded, size: 18),
                          label: const Text('Complete Task'),
                        ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                        ),
                        onPressed: () async {
                          await provider.completeCurrentFocusBlock();
                        },
                        icon: const Icon(Icons.flag_rounded, size: 18),
                        label: const Text('End & Save Elapsed'),
                      ),
                    ],
                  ),

                  // Optional Research Milestones Checklist inside Fullscreen View
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.checklist_rounded,
                                color: Colors.white, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Milestones (${rm.milestones.where((m) => m.isCompleted).length}/${rm.milestones.length})',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (rm.milestones.isEmpty)
                          Text(
                            'No milestones added yet. Add optional milestones in Research Mode to check them off during sessions.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 13,
                            ),
                          )
                        else
                          ...rm.milestones.map(
                            (m) => CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: m.isCompleted,
                              activeColor: const Color(0xFF34D399),
                              checkColor: Colors.black,
                              side: const BorderSide(color: Colors.white70),
                              title: Text(
                                m.title,
                                style: TextStyle(
                                  color: Colors.white,
                                  decoration: m.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              onChanged: (_) =>
                                  provider.toggleResearchMilestone(m.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
