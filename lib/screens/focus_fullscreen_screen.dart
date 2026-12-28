import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';

/// Dedicated Fullscreen Research Mode with True AMOLED Battery-Saver.
///
/// - Pure true-black (#000000) canvas so AMOLED pixels stay off and save battery.
/// - Dim, low-opacity typography for countdown timer & controls.
/// - Auto-fades controls after 5 seconds of inactivity (tap anywhere to reveal).
/// - Periodic subtle pixel-shifting to prevent OLED burn-in on long sessions.
class FocusFullscreenScreen extends StatefulWidget {
  final Duration controlsFadeDelay;
  final Duration pixelShiftInterval;

  const FocusFullscreenScreen({
    super.key,
    this.controlsFadeDelay = const Duration(seconds: 5),
    this.pixelShiftInterval = const Duration(seconds: 45),
  });

  @override
  State<FocusFullscreenScreen> createState() => _FocusFullscreenScreenState();
}

class _FocusFullscreenScreenState extends State<FocusFullscreenScreen> {
  static const List<Offset> _pixelShiftOffsets = [
    Offset(0, 0),
    Offset(4, -3),
    Offset(6, 2),
    Offset(2, 5),
    Offset(-4, 4),
    Offset(-6, -1),
    Offset(-3, -5),
    Offset(3, -4),
  ];

  bool _controlsVisible = true;
  int _pixelShiftStep = 0;
  Timer? _fadeTimer;
  Timer? _pixelShiftTimer;

  @override
  void initState() {
    super.initState();
    _scheduleControlFade();
    _pixelShiftTimer = Timer.periodic(widget.pixelShiftInterval, (_) {
      if (!mounted) return;
      setState(() {
        _pixelShiftStep = (_pixelShiftStep + 1) % _pixelShiftOffsets.length;
      });
    });
  }

  void _scheduleControlFade() {
    _fadeTimer?.cancel();
    _fadeTimer = Timer(widget.controlsFadeDelay, () {
      if (!mounted) return;
      setState(() => _controlsVisible = false);
    });
  }

  void _revealControls() {
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _scheduleControlFade();
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    _pixelShiftTimer?.cancel();
    super.dispose();
  }

  String _formatSeconds(int total) {
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final rm = provider.researchMode;
    final fs = provider.focusSettings;
    final focusedTask = provider.focusedTask;
    final totalSecs = provider.focusDurationSeconds;
    final remaining = provider.focusRemainingSeconds;
    final progress = totalSecs <= 0
        ? 0.0
        : (1.0 - (remaining / totalSecs)).clamp(0.0, 1.0);
    final shift = _pixelShiftOffsets[_pixelShiftStep];

    // Dim, low-opacity AMOLED-friendly tones
    final dimTimerColor = Colors.white.withValues(alpha: 0.44);
    final dimTitleColor = Colors.white.withValues(alpha: 0.36);
    final dimMutedColor = Colors.white.withValues(alpha: 0.24);
    final dimControlBg = Colors.white.withValues(alpha: 0.07);
    final dimControlBorder = Colors.white.withValues(alpha: 0.16);
    final dimControlText = Colors.white.withValues(alpha: 0.62);

    return Material(
      key: const ValueKey('research_amoled_canvas'),
      color: const Color(0xFF000000),
      child: GestureDetector(
        key: const ValueKey('research_amoled_tap_surface'),
        behavior: HitTestBehavior.opaque,
        onTap: _revealControls,
        child: Container(
          color: const Color(0xFF000000),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Transform.translate(
                  key: const ValueKey('research_pixel_shift_layer'),
                  offset: shift,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 32),
                    children: [
                      // Top Bar (auto-fades after 5s inactivity)
                      AnimatedOpacity(
                        key: const ValueKey('research_controls_opacity'),
                        opacity: _controlsVisible ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 450),
                        child: IgnorePointer(
                          ignoring: !_controlsVisible,
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: dimControlBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: dimControlBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.science_rounded,
                                      size: 15,
                                      color: dimControlText,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'RESEARCH MODE · AMOLED SAVER',
                                      style: TextStyle(
                                        color: dimControlText,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: dimControlText,
                                  backgroundColor: dimControlBg,
                                  side: BorderSide(color: dimControlBorder),
                                ),
                                onPressed: () {
                                  _revealControls();
                                  provider.minimizeFullscreenSession();
                                },
                                icon: const Icon(
                                  Icons.picture_in_picture_alt_rounded,
                                  size: 17,
                                ),
                                label: const Text('Minimize'),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Dim Session Title & Goal
                      Text(
                        focusedTask?.title ??
                            (rm.currentProject == 'Not set'
                                ? 'Research Mode Session'
                                : rm.currentProject),
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              color: dimTitleColor,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        provider.isSuppressingNotifications
                            ? 'Goal: ${rm.currentGoal} · Research Shield Active'
                            : 'Goal: ${rm.currentGoal} · ${fs.mode.label}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: dimMutedColor,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 36),

                      // Minimalist Dim Countdown Timer Ring on Pure #000000
                      Center(
                        child: SizedBox(
                          width: 248,
                          height: 248,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 238,
                                height: 238,
                                child: CircularProgressIndicator(
                                  value: progress,
                                  strokeWidth: 4,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.08),
                                  valueColor: AlwaysStoppedAnimation(
                                    Colors.white.withValues(alpha: 0.28),
                                  ),
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _formatSeconds(remaining),
                                    key: const ValueKey(
                                      'research_amoled_timer_text',
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .displayLarge
                                        ?.copyWith(
                                          color: dimTimerColor,
                                          fontWeight: FontWeight.w300,
                                          fontSize: 58,
                                          letterSpacing: 2.0,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Elapsed ${_formatSeconds(provider.focusActualElapsedSeconds)} · ${(progress * 100).round()}%',
                                    style: TextStyle(
                                      color: dimMutedColor,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Subtle Tap Hint when Controls are Hidden
                      AnimatedOpacity(
                        opacity: _controlsVisible ? 0.0 : 0.45,
                        duration: const Duration(milliseconds: 450),
                        child: Text(
                          'Tap anywhere to reveal controls',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.35),
                            fontSize: 11.5,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Auto-Fading Controls & Milestones
                      AnimatedOpacity(
                        key: const ValueKey('research_actions_opacity'),
                        opacity: _controlsVisible ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 450),
                        child: IgnorePointer(
                          ignoring: !_controlsVisible,
                          child: Column(
                            children: [
                              // Subtle Progress Line
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 4,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.08),
                                  valueColor: AlwaysStoppedAnimation(
                                    Colors.white.withValues(alpha: 0.32),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Dim Action Buttons
                              Wrap(
                                spacing: 12,
                                runSpacing: 10,
                                alignment: WrapAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.12),
                                      foregroundColor:
                                          Colors.white.withValues(alpha: 0.82),
                                      side: BorderSide(
                                        color:
                                            Colors.white.withValues(alpha: 0.24),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                        vertical: 14,
                                      ),
                                    ),
                                    onPressed: () {
                                      _revealControls();
                                      provider.toggleFocusTimer();
                                    },
                                    icon: Icon(
                                      provider.isFocusRunning
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                    ),
                                    label: Text(
                                      provider.isFocusRunning
                                          ? 'Pause'
                                          : 'Resume',
                                    ),
                                  ),
                                  if (focusedTask != null &&
                                      !focusedTask.isCompleted)
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: const Color(0xFF10B981)
                                            .withValues(alpha: 0.14),
                                        foregroundColor: const Color(0xFF6EE7B7)
                                            .withValues(alpha: 0.85),
                                        side: BorderSide(
                                          color: const Color(0xFF10B981)
                                              .withValues(alpha: 0.3),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 14,
                                        ),
                                      ),
                                      onPressed: () {
                                        _revealControls();
                                        provider
                                            .completeFocusedTaskInSession();
                                      },
                                      icon: const Icon(
                                        Icons.check_circle_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Complete Task'),
                                    ),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: dimControlText,
                                      side: BorderSide(color: dimControlBorder),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 14,
                                      ),
                                    ),
                                    onPressed: () async {
                                      _revealControls();
                                      await provider.completeCurrentFocusBlock();
                                    },
                                    icon:
                                        const Icon(Icons.flag_rounded, size: 18),
                                    label: const Text('End & Save Elapsed'),
                                  ),
                                ],
                              ),

                              // Dim Milestones Panel
                              const SizedBox(height: 28),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.10),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.checklist_rounded,
                                          color: dimControlText,
                                          size: 17,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Research Milestones (${rm.milestones.where((m) => m.isCompleted).length}/${rm.milestones.length})',
                                            style: TextStyle(
                                              color: dimControlText,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    if (rm.milestones.isEmpty)
                                      Text(
                                        'No milestones added yet. Add optional milestones in Research Mode to check them off during sessions.',
                                        style: TextStyle(
                                          color: dimMutedColor,
                                          fontSize: 12.5,
                                        ),
                                      )
                                    else
                                      ...rm.milestones.map(
                                        (m) => CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          value: m.isCompleted,
                                          activeColor: const Color(0xFF34D399)
                                              .withValues(alpha: 0.65),
                                          checkColor: Colors.black,
                                          side: BorderSide(
                                            color: Colors.white
                                                .withValues(alpha: 0.35),
                                          ),
                                          title: Text(
                                            m.title,
                                            style: TextStyle(
                                              color: dimControlText,
                                              decoration: m.isCompleted
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                            ),
                                          ),
                                          onChanged: (_) {
                                            _revealControls();
                                            provider
                                                .toggleResearchMilestone(m.id);
                                          },
                                        ),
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
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
