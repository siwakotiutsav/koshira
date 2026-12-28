import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:uuid/uuid.dart';
import '../models/local_sync_models.dart';
import 'local_sync_crypto.dart';
import 'local_sync_merger.dart';

typedef FileSnapshotProvider = Map<String, dynamic> Function();
typedef FileSnapshotApplier = Future<void> Function(
  Map<String, dynamic> mergedSnapshot,
);

/// Continuous OneDrive / Shared Folder Sync File engine (`koshira-sync.json`).
///
/// - Watches the target sync file via OS filesystem notifications (`Directory.watch`)
///   plus a lightweight polling fallback for cloud-synced folders (OneDrive Files On-Demand).
/// - Performs strictly atomic writes (write to temp file, flush, atomic rename)
///   so cloud sync clients never read a partial or corrupted JSON file.
/// - Uses UUID + timestamp conflict-free merging (`LocalSyncMerger`) to avoid data loss.
class FileSyncService {
  static const Uuid _uuid = Uuid();

  FileSyncConfig _config = const FileSyncConfig();
  FileSnapshotProvider? _getSnapshot;
  FileSnapshotApplier? _applyMergedSnapshot;
  void Function(DateTime syncedAt, String status, String hash)? _onSyncUpdated;

  StreamSubscription<FileSystemEvent>? _dirWatcher;
  Timer? _pollTimer;
  Timer? _debounceTimer;
  bool _isSyncing = false;
  String _lastKnownHash = '';

  /// Detects a convenient default OneDrive sync file path on Windows/macOS/Linux
  /// if OneDrive is installed, without requiring elevated permissions.
  static String? detectDefaultOneDriveSyncPath() {
    try {
      final env = Platform.environment;
      final candidates = <String>[
        if (env['OneDrive'] != null && env['OneDrive']!.trim().isNotEmpty)
          env['OneDrive']!.trim(),
        if (env['OneDriveConsumer'] != null &&
            env['OneDriveConsumer']!.trim().isNotEmpty)
          env['OneDriveConsumer']!.trim(),
        if (env['OneDriveCommercial'] != null &&
            env['OneDriveCommercial']!.trim().isNotEmpty)
          env['OneDriveCommercial']!.trim(),
        if (env['HOME'] != null && env['HOME']!.trim().isNotEmpty)
          '${env['HOME']!.trim()}${Platform.pathSeparator}OneDrive',
      ];
      for (final dir in candidates) {
        if (Directory(dir).existsSync()) {
          final sep = Platform.pathSeparator;
          return '$dir${sep}Koshira${sep}koshira-sync.json';
        }
      }
    } catch (_) {}
    return null;
  }

  /// Atomically writes [content] to [targetPath] using temp file + flush + rename.
  static Future<void> writeAtomically(String targetPath, String content) async {
    final targetFile = File(targetPath);
    final parent = targetFile.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }
    final tmpPath = '$targetPath.tmp.${_uuid.v4().substring(0, 8)}';
    final tmpFile = File(tmpPath);
    final raf = await tmpFile.open(mode: FileMode.write);
    try {
      final bytes = utf8.encode(content);
      await raf.writeFrom(bytes);
      await raf.flush();
    } finally {
      await raf.close();
    }
    try {
      await tmpFile.rename(targetPath);
    } on FileSystemException {
      // On Windows, File.rename can occasionally fail if an antivirus/OneDrive
      // indexer momentarily holds a handle; retry once after replacing safely.
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetPath);
    }
  }

  Future<void> configure({
    required FileSyncConfig config,
    required FileSnapshotProvider getSnapshot,
    required FileSnapshotApplier applyMergedSnapshot,
    void Function(DateTime syncedAt, String status, String hash)? onSyncUpdated,
  }) async {
    await stop();
    _config = config;
    _getSnapshot = getSnapshot;
    _applyMergedSnapshot = applyMergedSnapshot;
    _onSyncUpdated = onSyncUpdated;
    _lastKnownHash = config.lastSyncedHash;

    if (!config.isConfigured) return;

    await _startWatching(config.filePath.trim());
  }

  Future<void> _startWatching(String filePath) async {
    final file = File(filePath);
    final dir = file.parent;
    final targetName = _basename(filePath).toLowerCase();

    try {
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _dirWatcher = dir
          .watch(
            events: FileSystemEvent.create |
                FileSystemEvent.modify |
                FileSystemEvent.move,
          )
          .listen(
        (evt) {
          if (_basename(evt.path).toLowerCase() != targetName) return;
          _debounceTimer?.cancel();
          _debounceTimer = Timer(const Duration(milliseconds: 600), () {
            unawaited(_checkRemoteUpdate());
          });
        },
        onError: (_) {},
      );
    } catch (_) {
      // Polling fallback below still runs cleanly even if OS dir watch fails
    }

    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      unawaited(_checkRemoteUpdate());
    });
  }

  Future<void> _checkRemoteUpdate() async {
    if (_isSyncing || !_config.isConfigured) return;
    final file = File(_config.filePath.trim());
    if (!await file.exists()) return;
    try {
      final raw = await file.readAsString();
      final hash = LocalSyncCrypto.contentHash(raw);
      if (hash != _lastKnownHash) {
        await syncNow();
      }
    } catch (_) {}
  }

  /// Performs a full merge between local state and the linked sync file,
  /// updating local state and performing an atomic write back to the sync file.
  Future<({bool ok, String status, DateTime? syncedAt, String hash})>
      syncNow() async {
    final path = _config.filePath.trim();
    if (!_config.enabled || path.isEmpty) {
      return (
        ok: false,
        status: 'Shared folder sync file is not enabled.',
        syncedAt: null,
        hash: _lastKnownHash,
      );
    }
    if (_isSyncing) {
      return (
        ok: false,
        status: 'Sync already in progress...',
        syncedAt: _config.lastSyncedAt,
        hash: _lastKnownHash,
      );
    }

    _isSyncing = true;
    try {
      final localSnap = _getSnapshot?.call() ?? <String, dynamic>{};
      final file = File(path);
      Map<String, dynamic> merged = localSnap;

      if (await file.exists()) {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            merged = LocalSyncMerger.mergeSnapshots(
              local: localSnap,
              remote: decoded,
            );
            await _applyMergedSnapshot?.call(merged);
          }
        }
      }

      final serialized = const JsonEncoder.withIndent('  ').convert(merged);
      await writeAtomically(path, serialized);

      final now = DateTime.now();
      final hash = LocalSyncCrypto.contentHash(serialized);
      _lastKnownHash = hash;
      final status = 'Synced atomically · ${_basename(path)}';
      _onSyncUpdated?.call(now, status, hash);
      return (ok: true, status: status, syncedAt: now, hash: hash);
    } catch (e) {
      final status = 'Sync error: could not read/write file ($e)';
      return (
        ok: false,
        status: status,
        syncedAt: _config.lastSyncedAt,
        hash: _lastKnownHash,
      );
    } finally {
      _isSyncing = false;
    }
  }

  static String _basename(String path) {
    final normalized = path.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx >= 0 ? normalized.substring(idx + 1) : normalized;
  }

  Future<void> stop() async {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;
    await _dirWatcher?.cancel();
    _dirWatcher = null;
  }
}
