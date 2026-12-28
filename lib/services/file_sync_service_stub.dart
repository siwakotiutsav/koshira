import '../models/local_sync_models.dart';

typedef FileSnapshotProvider = Map<String, dynamic> Function();
typedef FileSnapshotApplier = Future<void> Function(
  Map<String, dynamic> mergedSnapshot,
);

/// Web/non-IO stub for OneDrive / Shared Folder File Sync.
class FileSyncService {
  static String? detectDefaultOneDriveSyncPath() => null;

  static Future<void> writeAtomically(String targetPath, String content) async {}

  Future<void> configure({
    required FileSyncConfig config,
    required FileSnapshotProvider getSnapshot,
    required FileSnapshotApplier applyMergedSnapshot,
    void Function(DateTime syncedAt, String status, String hash)? onSyncUpdated,
  }) async {}

  Future<({bool ok, String status, DateTime? syncedAt, String hash})>
      syncNow() async => (
            ok: false,
            status: 'Shared folder file sync requires desktop or mobile filesystem access.',
            syncedAt: null,
            hash: '',
          );

  Future<void> stop() async {}
}
