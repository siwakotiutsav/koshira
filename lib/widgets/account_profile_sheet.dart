import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Compact device-sync status pill (no Google or cloud login required).
class AccountAvatarButton extends StatelessWidget {
  final bool onHeroBackground;

  const AccountAvatarButton({super.key, this.onHeroBackground = false});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final lan = provider.lanSyncConfig;
    final file = provider.fileSyncConfig;
    final aura = context.aura;
    final isLinked = lan.pairedDevices.isNotEmpty || file.isConfigured;

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => showAccountProfileSheet(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: onHeroBackground
              ? Colors.white.withValues(alpha: 0.18)
              : aura.primaryAccent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: onHeroBackground
                ? Colors.white.withValues(alpha: 0.35)
                : aura.glassBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isLinked ? Icons.sync_lock_rounded : Icons.devices_rounded,
              size: 16,
              color: onHeroBackground ? Colors.white : aura.primaryAccent,
            ),
            const SizedBox(width: 6),
            Text(
              isLinked ? 'Sync Active' : 'Local Sync',
              style: TextStyle(
                color: onHeroBackground ? Colors.white : null,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showAccountProfileSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => const _DeviceSyncStatusSheet(),
  );
}

class _DeviceSyncStatusSheet extends StatelessWidget {
  const _DeviceSyncStatusSheet();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final lan = provider.lanSyncConfig;
    final file = provider.fileSyncConfig;
    final aura = context.aura;

    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: aura.primaryAccent.withValues(alpha: 0.16),
                child: Icon(
                  Icons.verified_user_rounded,
                  color: aura.primaryAccent,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lan.deviceName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      'Fingerprint: ${lan.deviceFingerprint} · 100% Local-First',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Same-Wi-Fi Auto-Sync summary
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: aura.primaryAccent.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: aura.glassBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.wifi_tethering_rounded,
                      size: 18,
                      color: aura.primaryAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Same-Wi-Fi Auto-Sync (${lan.pairedDevices.length} paired)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  lan.lastStatus,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (lan.lastSyncedAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Last Wi-Fi sync: ${DateFormat('MMM d · h:mm a').format(lan.lastSyncedAt!)}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 10),

          // OneDrive / Shared Folder Sync File summary
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: aura.secondaryAccent.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: aura.glassBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.folder_copy_outlined,
                      size: 18,
                      color: aura.secondaryAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        file.isConfigured
                            ? 'Shared Folder Sync File Linked'
                            : 'Shared Folder Sync File (Not Linked)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  file.lastStatus,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (file.lastSyncedAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Last file sync: ${DateFormat('MMM d · h:mm a').format(file.lastSyncedAt!)}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),
          Row(
            children: [
              if (lan.pairedDevices.isNotEmpty)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: provider.isLocalSyncing
                        ? null
                        : () => provider.syncLanPeersNow(),
                    icon: const Icon(Icons.wifi_rounded, size: 18),
                    label: const Text('Sync Wi-Fi'),
                  ),
                ),
              if (lan.pairedDevices.isNotEmpty && file.isConfigured)
                const SizedBox(width: 8),
              if (file.isConfigured)
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: provider.isLocalSyncing
                        ? null
                        : () => provider.syncFileNow(),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Sync File'),
                  ),
                ),
              if (lan.pairedDevices.isEmpty && !file.isConfigured)
                Expanded(
                  child: Text(
                    'Configure Same-Wi-Fi Pairing or link a OneDrive koshira-sync.json file in Settings → Sync. No cloud account or telemetry required.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
