import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Dismissible onboarding banner displayed on Home and Settings -> Sync
/// teaching users Koshira's two privacy-first sync workflows:
/// 1. Pairing two devices securely on the same Wi-Fi (mDNS + QR / 6-digit PIN).
/// 2. Linking a OneDrive / shared-folder sync file (`koshira-sync.json`) for
///    continuous cross-network syncing.
class SyncOnboardingBanner extends StatelessWidget {
  final VoidCallback? onOpenSyncSettings;
  final bool compact;

  const SyncOnboardingBanner({
    super.key,
    this.onOpenSyncSettings,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    if (provider.syncOnboardingPrefs.dismissed) {
      return const SizedBox.shrink();
    }
    final aura = context.aura;

    return Card(
      key: const ValueKey('sync_onboarding_banner'),
      color: aura.primaryAccent.withValues(alpha: 0.09),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: aura.primaryAccent.withValues(alpha: 0.32),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 14 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.sync_lock_rounded,
                  color: aura.primaryAccent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Private Multi-Device Sync — Zero Cloud Accounts',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _BannerTipRow(
              number: '1',
              title: 'Same-Wi-Fi Auto-Sync:',
              body:
                  'Open Settings → Sync on both devices, tap Pair via QR / 6-Digit PIN once, and Koshira discovers & syncs automatically with encrypted LAN transfers.',
              accent: aura.primaryAccent,
            ),
            const SizedBox(height: 6),
            _BannerTipRow(
              number: '2',
              title: 'OneDrive / Shared Folder Sync File:',
              body:
                  'Select a single koshira-sync.json file inside your local OneDrive or synced folder for continuous cross-network syncing with atomic writes.',
              accent: aura.secondaryAccent,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (onOpenSyncSettings != null)
                  FilledButton.tonalIcon(
                    onPressed: onOpenSyncSettings,
                    icon: const Icon(Icons.settings_ethernet_rounded, size: 17),
                    label: const Text('Open Sync Settings'),
                  ),
                TextButton.icon(
                  key: const ValueKey('dismiss_sync_onboarding_banner_btn'),
                  onPressed: provider.dismissSyncOnboardingBanner,
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: const Text("Got it / Don't show again"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerTipRow extends StatelessWidget {
  final String number;
  final String title;
  final String body;
  final Color accent;

  const _BannerTipRow({
    required this.number,
    required this.title,
    required this.body,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.38),
              children: [
                TextSpan(
                  text: '$title ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                ),
                TextSpan(text: body),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
