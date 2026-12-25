import 'package:material_ui/material_ui.dart';
import '../services/os_overlay_bridge.dart';
import '../theme/aura_theme.dart';

enum AndroidRestrictedPermission {
  overlay,
  accessibility,
  deviceAdmin,
}

extension AndroidRestrictedPermissionX on AndroidRestrictedPermission {
  String get title => switch (this) {
        AndroidRestrictedPermission.overlay => 'Display Over Other Apps',
        AndroidRestrictedPermission.accessibility =>
          'Accessibility (Hard Lock Detox)',
        AndroidRestrictedPermission.deviceAdmin =>
          'Device Admin (Anti-Uninstall)',
      };

  String get toggleName => switch (this) {
        AndroidRestrictedPermission.overlay => 'Allow display over other apps',
        AndroidRestrictedPermission.accessibility =>
          'Koshira Hard Lock Blocker',
        AndroidRestrictedPermission.deviceAdmin =>
          'Koshira Hard Lock Protection',
      };

  String get explanation => switch (this) {
        AndroidRestrictedPermission.overlay =>
          'Android 13+ blocks sideloaded APKs from enabling floating timer overlays until you allow Restricted Settings.',
        AndroidRestrictedPermission.accessibility =>
          'Android 13+ blocks sideloaded APKs from enabling Accessibility services (needed for Hard Lock Detox blocking) until you allow Restricted Settings.',
        AndroidRestrictedPermission.deviceAdmin =>
          'Android 13+ may restrict Device Admin activation (anti-uninstall protection during active Hard Lock) for sideloaded APKs until you allow Restricted Settings.',
      };

  bool isGrantedIn(NativeOverlayPermissions perms) => switch (this) {
        AndroidRestrictedPermission.overlay => perms.overlayGranted,
        AndroidRestrictedPermission.accessibility => perms.detoxAccessGranted,
        AndroidRestrictedPermission.deviceAdmin => perms.deviceAdminActive,
      };
}

/// Pure-Dart state helper that tracks when the user navigated to Android
/// Settings to enable Overlay, Accessibility, or Device Admin and determines
/// on `onResume()` / `AppLifecycleState.resumed` whether Android denied or
/// restricted the permission so Koshira can show the guided helper dialog.
class RestrictedSettingsPermissionTracker {
  AndroidRestrictedPermission? _pendingPermission;
  NativeOverlayPermissions _latestPermissions = const NativeOverlayPermissions();

  AndroidRestrictedPermission? get pendingPermission => _pendingPermission;
  NativeOverlayPermissions get latestPermissions => _latestPermissions;

  /// Records that the user just launched the system screen for [permission].
  void markPermissionRequested(AndroidRestrictedPermission permission) {
    _pendingPermission = permission;
  }

  /// Updates live permission flags on resume and returns the blocked
  /// [AndroidRestrictedPermission] if the user returned without the requested
  /// permission being granted. Returns `null` if granted or nothing pending.
  AndroidRestrictedPermission? handleResumePermissions(
    NativeOverlayPermissions current,
  ) {
    _latestPermissions = current;
    final pending = _pendingPermission;
    _pendingPermission = null;
    if (pending == null) return null;
    if (pending.isGrantedIn(current)) return null;
    return pending;
  }

  void clearPending() {
    _pendingPermission = null;
  }
}

/// Guided step-by-step helper dialog shown whenever Android 13/14/15+ blocks
/// or restricts Overlay, Accessibility, or Device Admin permissions on a
/// GitHub Releases sideloaded APK.
Future<void> showRestrictedSettingsHelperDialog(
  BuildContext context, {
  required AndroidRestrictedPermission permission,
  VoidCallback? onOpenAppInfo,
  VoidCallback? onRetryPermission,
  VoidCallback? onContinueWithout,
}) {
  final aura = context.aura;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.security_rounded, color: aura.primaryAccent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Allow Restricted Settings',
              style: Theme.of(ctx)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: aura.primaryAccent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: aura.glassBorder),
              ),
              child: Text(
                'Blocked permission: ${permission.title}\n${permission.explanation}',
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ),
            const SizedBox(height: 14),
            const _StepRow(
              step: '1',
              text:
                  'Tap "Open App Info" below, tap the (⋮) three-dot menu in the top-right corner, and choose "Allow restricted settings" (confirm with your PIN or fingerprint).',
            ),
            const SizedBox(height: 10),
            _StepRow(
              step: '2',
              text:
                  'Return to Koshira and enable "${permission.toggleName}". Status updates automatically when you return — no app restart needed.',
            ),
          ],
        ),
      ),
      actions: [
        if (onContinueWithout != null)
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              onContinueWithout();
            },
            child: const Text('Continue without'),
          ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Later'),
        ),
        if (onRetryPermission != null)
          OutlinedButton(
            key: const ValueKey('restricted_retry_toggle_btn'),
            onPressed: () {
              Navigator.of(ctx).pop();
              onRetryPermission();
            },
            child: const Text('Open Toggle'),
          ),
        FilledButton.icon(
          key: const ValueKey('restricted_open_app_info_btn'),
          onPressed: () async {
            Navigator.of(ctx).pop();
            if (onOpenAppInfo != null) {
              onOpenAppInfo();
            } else {
              await OsOverlayBridge.openAppInfoSettings();
            }
          },
          icon: const Icon(Icons.info_outline_rounded, size: 18),
          label: const Text('Open App Info'),
        ),
      ],
    ),
  );
}

class _StepRow extends StatelessWidget {
  final String step;
  final String text;

  const _StepRow({required this.step, required this.text});

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: aura.primaryAccent.withValues(alpha: 0.18),
          child: Text(
            step,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: aura.primaryAccent,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
      ],
    );
  }
}
