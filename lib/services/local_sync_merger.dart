/// UUID & timestamp-based conflict-free merger for Koshira's local-first sync
/// (used identically by Same-Wi-Fi Auto-Sync and OneDrive / Shared Folder File Sync).
/// Ensures changes from both devices merge cleanly without overwriting data.
class LocalSyncMerger {
  /// Merges two serialized Koshira workspace snapshots (`exportLocalBackupJson` format).
  static Map<String, dynamic> mergeSnapshots({
    required Map<String, dynamic> local,
    required Map<String, dynamic> remote,
  }) {
    final localUpdated = _parseTime(local['updatedAt']);
    final remoteUpdated = _parseTime(remote['updatedAt']);
    final remoteIsNewer = remoteUpdated.isAfter(localUpdated);

    final merged = Map<String, dynamic>.from(remoteIsNewer ? remote : local);
    final now = DateTime.now();
    final latest = localUpdated.isAfter(remoteUpdated)
        ? localUpdated
        : remoteUpdated;
    merged['updatedAt'] =
        (now.isAfter(latest) ? now : latest).toIso8601String();
    merged['koshiraSnapshotVersion'] = 3;

    // 1. Merge Lists by UUID
    merged['lists'] = _mergeById(
      _asMapList(local['lists']),
      _asMapList(remote['lists']),
      remoteIsNewer: remoteIsNewer,
    );

    // 2. Merge Todos by UUID + timestamp + subtask union
    merged['todos'] = _mergeTodos(
      _asMapList(local['todos']),
      _asMapList(remote['todos']),
      remoteIsNewer: remoteIsNewer,
    );

    // 3. Merge Local Events by UUID
    merged['localEvents'] = _mergeById(
      _asMapList(local['localEvents']),
      _asMapList(remote['localEvents']),
      remoteIsNewer: remoteIsNewer,
    );

    // 4. Merge Alarms by UUID
    merged['alarms'] = _mergeById(
      _asMapList(local['alarms']),
      _asMapList(remote['alarms']),
      remoteIsNewer: remoteIsNewer,
    );

    // 5. Merge Habits by UUID + union of completedDateKeys (never lose streaks!)
    merged['habits'] = _mergeHabits(
      _asMapList(local['habits']),
      _asMapList(remote['habits']),
      remoteIsNewer: remoteIsNewer,
    );

    // 6. Merge Research / Focus History by UUID
    merged['focusHistory'] = _mergeById(
      _asMapList(local['focusHistory']),
      _asMapList(remote['focusHistory']),
      remoteIsNewer: remoteIsNewer,
    );

    // 7. Merge Research Mode milestones by UUID
    if (local['researchMode'] is Map<String, dynamic> &&
        remote['researchMode'] is Map<String, dynamic>) {
      final lrm = Map<String, dynamic>.from(
        local['researchMode'] as Map<String, dynamic>,
      );
      final rrm = Map<String, dynamic>.from(
        remote['researchMode'] as Map<String, dynamic>,
      );
      final mergedRm = Map<String, dynamic>.from(remoteIsNewer ? rrm : lrm);
      mergedRm['milestones'] = _mergeById(
        _asMapList(lrm['milestones']),
        _asMapList(rrm['milestones']),
        remoteIsNewer: remoteIsNewer,
      );
      merged['researchMode'] = mergedRm;
    }

    // 8. Preserve briefingConfig, prefs, nepaliCalendarPrefs from newer snapshot
    if (local['briefingConfig'] is Map && remote['briefingConfig'] is Map) {
      merged['briefingConfig'] =
          remoteIsNewer ? remote['briefingConfig'] : local['briefingConfig'];
    }
    if (local['prefs'] is Map && remote['prefs'] is Map) {
      final base = Map<String, dynamic>.from(
        (remoteIsNewer ? local['prefs'] : remote['prefs']) as Map,
      );
      final newer = Map<String, dynamic>.from(
        (remoteIsNewer ? remote['prefs'] : local['prefs']) as Map,
      );
      merged['prefs'] = {...base, ...newer};
    }

    return merged;
  }

  static List<Map<String, dynamic>> _mergeTodos(
    List<Map<String, dynamic>> local,
    List<Map<String, dynamic>> remote, {
    required bool remoteIsNewer,
  }) {
    final map = <String, Map<String, dynamic>>{};
    for (final item in local) {
      final id = item['id'] as String? ?? '';
      if (id.isNotEmpty) map[id] = Map<String, dynamic>.from(item);
    }
    for (final r in remote) {
      final id = r['id'] as String? ?? '';
      if (id.isEmpty) continue;
      final l = map[id];
      if (l == null) {
        map[id] = Map<String, dynamic>.from(r);
        continue;
      }
      final lTime = _itemTimestamp(l);
      final rTime = _itemTimestamp(r);
      final pickRemote = rTime.isAfter(lTime) ||
          (rTime.isAtSameMomentAs(lTime) && remoteIsNewer);
      final winner = Map<String, dynamic>.from(pickRemote ? r : l);

      // Union subtasks by ID so subtasks added on either device survive
      final lSubs = _asMapList(l['subtasks']);
      final rSubs = _asMapList(r['subtasks']);
      winner['subtasks'] = _mergeById(
        lSubs,
        rSubs,
        remoteIsNewer: pickRemote,
      );

      // Preserve completion if either side marked it completed more recently
      if (l['isCompleted'] == true || r['isCompleted'] == true) {
        if (rTime.isAtSameMomentAs(lTime)) {
          winner['isCompleted'] = true;
        }
      }
      map[id] = winner;
    }
    return map.values.toList();
  }

  static List<Map<String, dynamic>> _mergeHabits(
    List<Map<String, dynamic>> local,
    List<Map<String, dynamic>> remote, {
    required bool remoteIsNewer,
  }) {
    final map = <String, Map<String, dynamic>>{};
    for (final item in local) {
      final id = item['id'] as String? ?? '';
      if (id.isNotEmpty) map[id] = Map<String, dynamic>.from(item);
    }
    for (final r in remote) {
      final id = r['id'] as String? ?? '';
      if (id.isEmpty) continue;
      final l = map[id];
      if (l == null) {
        map[id] = Map<String, dynamic>.from(r);
        continue;
      }
      final winner = Map<String, dynamic>.from(remoteIsNewer ? r : l);
      final mergedKeys = <String>{
        ...((l['completedDateKeys'] as List<dynamic>? ?? const [])
            .map((e) => '$e')),
        ...((r['completedDateKeys'] as List<dynamic>? ?? const [])
            .map((e) => '$e')),
      }.toList()
        ..sort();
      winner['completedDateKeys'] = mergedKeys;
      map[id] = winner;
    }
    return map.values.toList();
  }

  static List<Map<String, dynamic>> _mergeById(
    List<Map<String, dynamic>> local,
    List<Map<String, dynamic>> remote, {
    required bool remoteIsNewer,
  }) {
    final map = <String, Map<String, dynamic>>{};
    for (final item in local) {
      final id = item['id'] as String? ?? '';
      if (id.isNotEmpty) map[id] = Map<String, dynamic>.from(item);
    }
    for (final r in remote) {
      final id = r['id'] as String? ?? '';
      if (id.isEmpty) continue;
      final l = map[id];
      if (l == null) {
        map[id] = Map<String, dynamic>.from(r);
      } else {
        final lTime = _itemTimestamp(l);
        final rTime = _itemTimestamp(r);
        if (rTime.isAfter(lTime) ||
            (rTime.isAtSameMomentAs(lTime) && remoteIsNewer)) {
          map[id] = Map<String, dynamic>.from(r);
        }
      }
    }
    return map.values.toList();
  }

  static DateTime _itemTimestamp(Map<String, dynamic> item) {
    final updated = item['updatedAt'] as String?;
    if (updated != null) {
      final parsed = DateTime.tryParse(updated);
      if (parsed != null) return parsed;
    }
    final completed = item['completedAt'] as String?;
    if (completed != null) {
      final parsed = DateTime.tryParse(completed);
      if (parsed != null) return parsed;
    }
    final created = item['createdAt'] as String?;
    if (created != null) {
      final parsed = DateTime.tryParse(created);
      if (parsed != null) return parsed;
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  static DateTime _parseTime(dynamic raw) {
    if (raw is String) {
      final dt = DateTime.tryParse(raw);
      if (dt != null) return dt;
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  static List<Map<String, dynamic>> _asMapList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map<String, dynamic>>().toList();
  }
}
