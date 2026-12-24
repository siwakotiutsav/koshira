import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../services/device_bridge.dart';
import '../services/os_overlay_bridge.dart';
import '../theme/aura_theme.dart';

/// Guided Android OEM Battery-Kill Guard (Pixel, Samsung, Xiaomi/HyperOS,
/// OnePlus/OxygenOS) so Hard Lock schedules, "Hey Koshira" wake word, and
/// floating Research timers stay alive reliably in the background.
class BatteryGuardScreen extends StatefulWidget {
  const BatteryGuardScreen({super.key});

  @override
  State<BatteryGuardScreen> createState() => _BatteryGuardScreenState();
}

class _BatteryGuardScreenState extends State<BatteryGuardScreen>
    with WidgetsBindingObserver {
  bool _isUnrestricted = true;
  String _deviceLabel = 'Android Device';

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
    }
  }

  Future<void> _refreshStatus() async {
    final unrestricted = await DeviceBridge.isIgnoringBatteryOptimizations();
    final hw = await DeviceBridge.getDeviceHardwareInfo();
    if (!mounted) return;
    setState(() {
      _isUnrestricted = unrestricted;
      final label = '${hw.manufacturer} ${hw.model}'.trim();
      if (label.isNotEmpty) _deviceLabel = label;
    });
  }

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Scaffold(
      appBar: AppBar(title: const Text('Battery & Background Reliability')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                colors: aura.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _isUnrestricted
                          ? Icons.verified_user_rounded
                          : Icons.battery_alert_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isUnrestricted
                                ? 'Background Protection Active'
                                : 'Battery Optimization May Kill Koshira',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          Text(
                            _deviceLabel,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Exempting Koshira from aggressive battery killing ensures Hard Lock schedules, "Hey Koshira" hands-free wake word, Morning Briefings, and floating Research timers stay alive reliably.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                if (_isAndroid) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF3B0764),
                        ),
                        onPressed: () async {
                          await DeviceBridge.requestIgnoreBatteryOptimizations();
                          await _refreshStatus();
                        },
                        icon: const Icon(Icons.battery_saver_rounded, size: 18),
                        label: Text(
                          _isUnrestricted
                              ? 'Verify Exemption'
                              : 'Allow Unrestricted Battery',
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                        ),
                        onPressed: OsOverlayBridge.openAppInfoSettings,
                        icon: const Icon(Icons.settings_outlined, size: 18),
                        label: const Text('Open App Info'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Manufacturer Setup Guides',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          const _OemGuideCard(
            brand: 'Google Pixel (Android 14–16)',
            steps: [
              'Open App Info → App battery usage.',
              'Enable "Allow background usage" and tap it to choose Unrestricted.',
              'Keep Notifications & Alarms enabled so Hard Lock schedules fire on time.',
            ],
          ),
          const _OemGuideCard(
            brand: 'Samsung Galaxy (One UI)',
            steps: [
              'Open App Info → Battery → select Unrestricted.',
              'Go to Device Care → Battery → Background usage limits → Never auto sleeping apps → add Koshira.',
            ],
          ),
          const _OemGuideCard(
            brand: 'Xiaomi / Redmi / POCO (MIUI / HyperOS)',
            steps: [
              'Open App Info → enable Autostart (Background autostart).',
              'Tap Battery saver → choose No restrictions.',
              'In Recents, long-press Koshira and tap the Lock icon so HyperOS does not swipe-kill it.',
            ],
          ),
          const _OemGuideCard(
            brand: 'OnePlus / Oppo / Realme (OxygenOS / ColorOS)',
            steps: [
              'Open App Info → Battery usage → enable Allow background activity and Allow auto-launch.',
              'Disable "Pause app activity if unused" inside App Info.',
            ],
          ),
        ],
      ),
    );
  }
}

class _OemGuideCard extends StatelessWidget {
  final String brand;
  final List<String> steps;

  const _OemGuideCard({required this.brand, required this.steps});

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.phone_android_rounded,
                    size: 18, color: aura.primaryAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    brand,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...steps.asMap().entries.map(
                  (e) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${e.key + 1}. ${e.value}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(height: 1.4),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
