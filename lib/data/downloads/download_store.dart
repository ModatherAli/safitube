import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../../domain/entities/download.dart';

/// Hive-backed persistence for download metadata (keyed by item key).
class DownloadStore {
  DownloadStore({Box<Map>? box}) : _box = box ?? _defaultBox();

  static const String boxName = 'downloads';

  final Box<Map> _box;

  static Box<Map> _defaultBox() => Hive.box<Map>(boxName);

  Future<List<DownloadItem>> loadAll() async {
    final items = <DownloadItem>[];
    // Records are decoded independently: a corrupt entry is dropped instead
    // of making the whole downloads list unreadable.
    for (final key in _box.keys.toList()) {
      final value = _box.get(key);
      if (value == null) continue;
      try {
        final item = DownloadItem.fromJson(value);
        if (item.videoId.isEmpty) continue;
        items.add(item);
      } catch (_) {
        await _box.delete(key);
      }
    }
    items.sort((a, b) {
      // Completed List newest-first; active ahead.
      if (a.isCompleted && b.isActive) return 1;
      if (a.isActive && b.isCompleted) return -1;
      return (b.completedAt ?? DateTime(0)).compareTo(
        a.completedAt ?? DateTime(0),
      );
    });
    return items;
  }

  Future<void> save(DownloadItem item) => _box.put(item.key, item.toJson());

  Future<void> remove(String key) => _box.delete(key);

  DownloadItem? byKey(String key) {
    final value = _box.get(key);
    if (value == null) return null;
    try {
      return DownloadItem.fromJson(value);
    } catch (_) {
      return null;
    }
  }
}
