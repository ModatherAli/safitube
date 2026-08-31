import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import 'models/download_item.dart';

/// Hive-backed persistence for download metadata (keyed by item key).
class DownloadStore {
  DownloadStore({Box<Map>? box}) : _box = box ?? _defaultBox();

  static const String boxName = 'downloads';

  final Box<Map> _box;

  static Box<Map> _defaultBox() => Hive.box<Map>(boxName);

  List<DownloadItem> loadAll() {
    final items = <DownloadItem>[];
    for (final value in _box.values) {
      items.add(DownloadItem.fromJson(value));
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
    return value == null ? null : DownloadItem.fromJson(value);
  }
}