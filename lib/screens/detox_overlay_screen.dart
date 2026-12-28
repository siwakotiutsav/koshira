import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Fullscreen Detox Enforcement Overlay displayed when a blocked app or site
/// is accessed during an active Detox session.
///
/// Supports:
/// - **Soft Block Mode**: 5-second countdown + motivational coaching.
/// - **Hard Block Mode**: Firm fullscreen lock showing 5-second auto-close
///   countdown, remaining time, goal, and current Research session.
class DetoxOverlayScreen extends StatefulWidget {
  final String blockedTarget;
  final VoidCallback onReturnToGoal;

  const DetoxOverlayScreen({
    super.key,
    required this.blockedTarget,
    required this.onReturnToGoal,
  });

  @override
  State<DetoxOverlayScreen> createState() => _DetoxOverlayScreenState();
}

class _DetoxOverlayScreenState extends State<DetoxOverlayScreen> {
  static const List<String> _softMessages = [
    'Stay focused. Your future self will thank you.',
    'This distraction can wait.',
    'Finish the current session first.',
  ];

  int _countdown = 5;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdown <= 1) {
        setState(() => _countdown = 0);
        t.cancel();
      } else {
        setState(() => _countdown--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final dm = provider.detoxMode;
    final isHard = dm.blockMode == DetoxBlockMode.hardBlock;
    final msgIndex = (5 - _countdown) % _softMessages.length;
    final currentSessionLabel = provider.isFocusRunning
        ? (provider.focusedTask?.title ??
            (provider.researchMode.currentProject == 'Not set'
                ? 'Research Mode'
                : 'Research: ${provider.researchMode.currentProject}'))
        : 'Detox Session (${dm.configuredMinutes} min)';

    return Material(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isHard
                ? const [Color(0xFF1E1B4B), Color(0xFF4C1D95), Color(0xFF312E81)]
                : aura.heroGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isHard ? Icons.lock_rounded : Icons.shield_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isHard ? 'HARD BLOCK MODE' : 'SOFT BLOCK MODE',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () {
                              if (provider.isSpeaking) {
                                provider.stopSpeaking();
                              } else {
                                final spoken = isHard
                                    ? 'Detox Mode active. You committed to this research session. Stay on track. Return to your goal: ${dm.currentFocusGoal}.'
                                    : 'Detox Mode active. ${_softMessages[msgIndex]}';
                                provider.speakText(spoken);
                              }
                            },
                            child: Icon(
                              provider.isSpeaking
                                  ? Icons.stop_rounded
                                  : Icons.volume_up_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Icon(
                      Icons.spa_rounded,
                      size: 46,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Detox Mode Active',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Blocked: ${widget.blockedTarget}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (!isHard) ...[
                      // Soft Block: 5-second countdown + motivational message
                      SizedBox(
                        width: 96,
                        height: 96,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 92,
                              height: 92,
                              child: CircularProgressIndicator(
                                value: _countdown / 5.0,
                                strokeWidth: 7,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.2),
                                valueColor:
                                    const AlwaysStoppedAnimation(Colors.white),
                              ),
                            ),
                            Text(
                              '${_countdown}s',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _softMessages[msgIndex],
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ] else ...[
                      // Hard Block: 5-second auto-close countdown + firm coaching
                      SizedBox(
                        width: 78,
                        height: 78,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 74,
                              height: 74,
                              child: CircularProgressIndicator(
                                value: _countdown / 5.0,
                                strokeWidth: 6,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.2),
                                valueColor:
                                    const AlwaysStoppedAnimation(Colors.white),
                              ),
                            ),
                            Text(
                              '${_countdown}s',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Blocked app — returning to Home / closing in ${_countdown}s',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'You committed to this research session.\nStay on track. Return to your goal.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),

                    // Session Context Card (Time Remaining · Current Goal · Current Focus Session)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Column(
                        children: [
                          _OverlayDetailRow(
                            icon: Icons.hourglass_bottom_rounded,
                            label: 'Time Remaining',
                            value: dm.formattedRemaining,
                          ),
                          const SizedBox(height: 8),
                          _OverlayDetailRow(
                            icon: Icons.flag_outlined,
                            label: 'Current Goal',
                            value: dm.currentFocusGoal,
                          ),
                          const SizedBox(height: 8),
                          _OverlayDetailRow(
                            icon: Icons.timer_outlined,
                            label: 'Current Session',
                            value: currentSessionLabel,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF3B0764),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () {
                          provider.dismissDetoxBlockOverlay();
                          widget.onReturnToGoal();
                        },
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Return to My Goal'),
                      ),
                    ),

                    // Soft Block ONLY: allow user to continue after 10-second countdown
                    if (!isHard) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _countdown == 0
                            ? () => provider.dismissDetoxBlockOverlay(
                                  allowSoftGrace: true,
                                )
                            : null,
                        child: Text(
                          _countdown > 0
                              ? 'Continue available in ${_countdown}s...'
                              : 'Continue Anyway',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverlayDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _OverlayDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: Colors.white70),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            fontSize: 12.5,
          ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
        ),
      ],
    );
  }
}
