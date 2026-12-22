import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Compact always-visible floating timer bubble (call-bubble style) when a
/// Focus, Research, or Detox session is active and minimized.
class FloatingSessionBubble extends StatelessWidget {
  final VoidCallback onOpenFocusTab;

  const FloatingSessionBubble({super.key, required this.onOpenFocusTab});

  String _fmt(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final focusRunning = provider.isFocusRunning;
    final detoxActive = provider.detoxMode.status == DetoxStatus.active;
    if (!focusRunning && !detoxActive) return const SizedBox.shrink();

    final label = focusRunning
        ? (provider.focusedTask?.title ??
            (provider.researchMode.currentProject == 'Not set'
                ? 'Research'
                : provider.researchMode.currentProject))
        : 'Detox Active';
    final timerText = focusRunning
        ? _fmt(provider.focusRemainingSeconds)
        : provider.detoxMode.formattedRemaining;
    final icon = focusRunning ? Icons.science_rounded : Icons.shield_rounded;
    final bgColor = focusRunning
        ? aura.primaryAccent
        : const Color(0xFF059669);

    return Material(
      key: const ValueKey('floating_session_timer_bubble'),
      elevation: 10,
      borderRadius: BorderRadius.circular(999),
      color: bgColor,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          if (focusRunning) {
            provider.openFullscreenSession(isResearch: true);
          } else {
            onOpenFocusTab();
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  timerText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (focusRunning) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.open_in_full_rounded,
                  color: Colors.white70,
                  size: 14,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
