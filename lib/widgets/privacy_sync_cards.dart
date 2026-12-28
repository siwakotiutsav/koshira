import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/local_sync_models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import 'koshira_qr_code.dart';

/// Same-Wi-Fi Auto-Sync settings card (mDNS discovery + one-time QR/PIN pairing
/// + OS-secure shared secrets + encrypted LAN sync + unpaired rejection).
class SameWifiSyncCard extends StatelessWidget {
  const SameWifiSyncCard({super.key});

  Future<void> _showHostPairingDialog(
    BuildContext context,
    AuraProvider provider,
  ) async {
    final pin = await provider.startLanPairingSession();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer<AuraProvider>(
        builder: (ctx, p, _) {
          final qrPayload = p.activeLanQrPayload ?? '';
          final activePin = p.activeLanPairingPin ?? pin;
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.qr_code_2_rounded),
                SizedBox(width: 8),
                Expanded(child: Text('Pair a Second Device')),
              ],
            ),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'On your other Koshira device (same Wi-Fi), tap "Enter PIN / QR" and scan or enter this one-time code:',
                      style: Theme.of(ctx).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    if (qrPayload.isNotEmpty) ...[
                      KoshiraPairingQrCode(payload: qrPayload, size: 172),
                      const SizedBox(height: 12),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            '6-DIGIT PAIRING PIN',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          SelectableText(
                            '${activePin.substring(0, 3)} ${activePin.substring(3)}',
                            style: Theme.of(ctx)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  letterSpacing: 4,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Device: ${p.lanSyncConfig.deviceName}\n'
                      'Address: ${p.localLanAddress}:${p.localLanPort}\n'
                      'Fingerprint: ${p.lanSyncConfig.deviceFingerprint}',
                      textAlign: TextAlign.center,
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                    if (qrPayload.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: qrPayload));
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Pairing QR payload copied — paste it on your second device.',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Copy QR Pairing Payload'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  p.cancelLanPairingSession();
                  Navigator.pop(ctx);
                },
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showJoinPairingDialog(
    BuildContext context,
    AuraProvider provider, {
    DiscoveredLanPeer? initialPeer,
  }) async {
    final hostCtrl = TextEditingController(text: initialPeer?.host ?? '');
    final portCtrl = TextEditingController(
      text: initialPeer != null && initialPeer.port > 0
          ? '${initialPeer.port}'
          : '',
    );
    final pinCtrl = TextEditingController();
    final qrCtrl = TextEditingController();
    String? feedback;
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final discovered = provider.discoveredLanPeers
              .where((p) => !p.isPaired)
              .toList();
          return AlertDialog(
            title: const Text('Pair With Koshira Device'),
            content: SizedBox(
              width: 390,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (discovered.isNotEmpty) ...[
                      Text(
                        'Discovered on your Wi-Fi (mDNS)',
                        style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 6),
                      ...discovered.map(
                        (peer) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.devices_rounded),
                          title: Text(peer.deviceName),
                          subtitle: Text(
                            '${peer.host}:${peer.port} · ${peer.fingerprint}',
                          ),
                          trailing: TextButton(
                            onPressed: () => setModalState(() {
                              hostCtrl.text = peer.host;
                              portCtrl.text = '${peer.port}';
                            }),
                            child: const Text('Select'),
                          ),
                        ),
                      ),
                      const Divider(),
                    ],
                    Text(
                      'Option A · Enter 6-Digit PIN',
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: hostCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Peer IP / Host',
                              hintText: '192.168.1.42',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: portCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Port',
                              hintText: '52410',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: pinCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: '6-Digit PIN from other device',
                        hintText: '123456',
                        isDense: true,
                      ),
                    ),
                    const Divider(),
                    Text(
                      'Option B · Paste Scanned QR Payload',
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: qrCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: '{"t":"koshira_pair_v1",...}',
                        isDense: true,
                      ),
                    ),
                    if (feedback != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        feedback!,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: Theme.of(ctx).colorScheme.primary,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        setModalState(() {
                          busy = true;
                          feedback = null;
                        });
                        ({bool ok, String message}) res;
                        if (qrCtrl.text.trim().isNotEmpty) {
                          res = await provider.pairFromQrPayload(qrCtrl.text);
                        } else {
                          res = await provider.pairWithLanPeer(
                            host: hostCtrl.text,
                            port: int.tryParse(portCtrl.text.trim()) ?? 0,
                            pin: pinCtrl.text.replaceAll(' ', ''),
                          );
                        }
                        if (!ctx.mounted) return;
                        setModalState(() {
                          busy = false;
                          feedback = res.message;
                        });
                        if (res.ok) {
                          Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res.message)),
                            );
                          }
                        }
                      },
                child: Text(busy ? 'Pairing...' : 'Pair Securely'),
              ),
            ],
          );
        },
      ),
    );
    hostCtrl.dispose();
    portCtrl.dispose();
    pinCtrl.dispose();
    qrCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final lan = provider.lanSyncConfig;
    final aura = context.aura;
    final discovered = provider.discoveredLanPeers;

    return Card(
      key: const ValueKey('same_wifi_sync_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.wifi_tethering_rounded, color: aura.primaryAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Same-Wi-Fi Auto-Sync (Encrypted LAN)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'mDNS discovery · One-time QR/PIN pairing · Rejects unpaired devices',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: lan.enabled,
                  onChanged: provider.setLanSyncEnabled,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: aura.primaryAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: aura.glassBorder),
              ),
              child: Text(
                'This Device: ${lan.deviceName} · Fingerprint ${lan.deviceFingerprint}\n'
                '${lan.lastStatus}'
                '${lan.lastSyncedAt != null ? ' · Last synced ${DateFormat('MMM d, h:mm a').format(lan.lastSyncedAt!)}' : ''}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (lan.enabled) ...[
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: lan.autoSyncOnLan,
                onChanged: provider.setLanAutoSync,
                title: const Text('Auto-Sync Changes on Same Wi-Fi'),
                subtitle: const Text(
                  'Automatically merges updates with paired devices using UUID/timestamp rules',
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('show_lan_pairing_qr_btn'),
                    onPressed: () => _showHostPairingDialog(context, provider),
                    icon: const Icon(Icons.qr_code_rounded, size: 18),
                    label: const Text('Show QR / 6-Digit PIN'),
                  ),
                  FilledButton.tonalIcon(
                    key: const ValueKey('pair_lan_device_btn'),
                    onPressed: () => _showJoinPairingDialog(context, provider),
                    icon: const Icon(Icons.pin_outlined, size: 18),
                    label: const Text('Enter PIN / QR'),
                  ),
                  OutlinedButton.icon(
                    onPressed: provider.triggerLanDiscovery,
                    icon: const Icon(Icons.radar_rounded, size: 18),
                    label: const Text('Scan Wi-Fi'),
                  ),
                  if (lan.pairedDevices.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: provider.isLocalSyncing
                          ? null
                          : () => provider.syncLanPeersNow(),
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('Sync Now'),
                    ),
                ],
              ),

              if (discovered.isNotEmpty) ...[
                const Divider(height: 20),
                Text(
                  'Nearby Koshira Instances (${discovered.length})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                ...discovered.map(
                  (peer) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      peer.isPaired
                          ? Icons.verified_rounded
                          : Icons.devices_other_rounded,
                      color: peer.isPaired
                          ? aura.googleBadge
                          : aura.secondaryAccent,
                    ),
                    title: Text(peer.deviceName),
                    subtitle: Text(
                      '${peer.host}:${peer.port} · ${peer.fingerprint}',
                    ),
                    trailing: peer.isPaired
                        ? const Chip(label: Text('Paired'))
                        : TextButton(
                            onPressed: () => _showJoinPairingDialog(
                              context,
                              provider,
                              initialPeer: peer,
                            ),
                            child: const Text('Pair'),
                          ),
                  ),
                ),
              ],

              if (lan.pairedDevices.isNotEmpty) ...[
                const Divider(height: 20),
                Text(
                  'Paired Devices (${lan.pairedDevices.length})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                ...lan.pairedDevices.map(
                  (dev) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.lock_rounded,
                      color: aura.googleBadge,
                      size: 19,
                    ),
                    title: Text(dev.deviceName),
                    subtitle: Text(
                      'Fingerprint: ${dev.fingerprint}'
                      '${dev.lastSyncedAt != null ? ' · Synced ${DateFormat('h:mm a').format(dev.lastSyncedAt!)}' : ''}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Unpair & delete secret key',
                      icon: const Icon(Icons.link_off_rounded, size: 19),
                      onPressed: () => provider.unpairLanDevice(dev.deviceId),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// OneDrive / Shared Folder Sync File settings card (`koshira-sync.json`)
/// with continuous file watching, atomic temp+rename writes, last-synced status,
/// and manual Sync Now button.
class SharedFolderFileSyncCard extends StatefulWidget {
  const SharedFolderFileSyncCard({super.key});

  @override
  State<SharedFolderFileSyncCard> createState() =>
      _SharedFolderFileSyncCardState();
}

class _SharedFolderFileSyncCardState extends State<SharedFolderFileSyncCard> {
  late TextEditingController _pathCtrl;
  bool _initialized = false;

  @override
  void dispose() {
    if (_initialized) _pathCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final cfg = provider.fileSyncConfig;
    final aura = context.aura;

    if (!_initialized) {
      _pathCtrl = TextEditingController(text: cfg.filePath);
      _initialized = true;
    } else if (_pathCtrl.text != cfg.filePath && cfg.filePath.isNotEmpty) {
      _pathCtrl.text = cfg.filePath;
    }

    return Card(
      key: const ValueKey('shared_folder_file_sync_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.folder_copy_outlined, color: aura.secondaryAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'OneDrive / Shared Folder Sync File',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Continuous watch · Atomic temp+rename writes · Cross-network sync',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Switch(
                  key: const ValueKey('file_sync_enable_switch'),
                  value: cfg.enabled,
                  onChanged: (v) async {
                    var path = _pathCtrl.text.trim();
                    if (v && path.isEmpty) {
                      path = provider.detectDefaultOneDriveSyncPath() ?? '';
                      if (path.isNotEmpty) {
                        _pathCtrl.text = path;
                      }
                    }
                    await provider.configureFileSync(
                      enabled: v,
                      filePath: path,
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('file_sync_path_field'),
              controller: _pathCtrl,
              decoration: const InputDecoration(
                labelText: 'Sync File Path (e.g., OneDrive/Koshira/koshira-sync.json)',
                hintText: r'C:\Users\you\OneDrive\Koshira\koshira-sync.json',
                isDense: true,
              ),
              onSubmitted: (val) => provider.configureFileSync(
                enabled: val.trim().isNotEmpty,
                filePath: val,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const ValueKey('file_sync_save_link_btn'),
                  onPressed: () async {
                    final p = _pathCtrl.text.trim();
                    if (p.isEmpty) return;
                    await provider.configureFileSync(
                      enabled: true,
                      filePath: p,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Linked sync file: $p')),
                      );
                    }
                  },
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: Text(cfg.isConfigured ? 'Update Path' : 'Link Sync File'),
                ),
                FilledButton.tonalIcon(
                  key: const ValueKey('file_sync_now_btn'),
                  onPressed: (!cfg.isConfigured || provider.isLocalSyncing)
                      ? null
                      : () async {
                          final res = await provider.syncFileNow();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res.status)),
                            );
                          }
                        },
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: const Text('Sync Now'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    final detected = provider.detectDefaultOneDriveSyncPath();
                    if (detected != null) {
                      setState(() => _pathCtrl.text = detected);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'OneDrive folder not auto-detected — enter your local synced folder path directly.',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.auto_awesome_outlined, size: 17),
                  label: const Text('Auto-Detect OneDrive'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Status: ${cfg.lastStatus}'
              '${cfg.lastSyncedAt != null ? '\nLast synced: ${DateFormat('MMM d, y · h:mm:ss a').format(cfg.lastSyncedAt!)}' : ''}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
