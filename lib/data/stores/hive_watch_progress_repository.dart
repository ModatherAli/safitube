import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../../domain/entities/watch_progress.dart';
import '../../domain/repositories/watch_progress_repository.dart';

/// Hive-backed playback positions, keyed by video id.
class HiveWatchProgressRepository implements WatchProgressRepository {
  HiveWatchProgressRepository({Box? box}) : _box = box ?? _defaultBox();

  static const boxName = 'watch_progress';

  final Box _box;

  static Box _defaultBox() => Hive.box(boxName);

  static const _maxEntries = 100;

  @override
  Future<WatchProgress?> get(String videoId) async {
    final raw = _box.get(videoId);
    if (raw is! Map) return null;
    try {
      final progress = WatchProgress.fromJson(raw);
      if (progress.videoId.isEmpty) return null;
      return progress;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> put(WatchProgress progress) async {
    await _box.put(progress.videoId, progress.toJson());
    await _evictOldest();
  }

  @override
  Future<List<WatchProgress>> loadAll() async {
    final entries = <WatchProgress>[];
    for (final key in _box.keys) {
      final raw = _box.get(key);
      if (raw is! Map) continue;
      try {
        final progress = WatchProgress.fromJson(raw);
        if (progress.videoId.isEmpty) continue;
        entries.add(progress);
      } catch (_) {
        await _box.delete(key);
      }
    }
    entries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return entries;
  }

  @override
  Future<void> remove(String videoId) async {
    await _box.delete(videoId);
  }

  /// Caps the store so decades of watching can't grow it unboundedly.
  Future<void> _evictOldest() async {
    if (_box.length <= _maxEntries) return;
    final all = await loadAll();
    for (final entry in all.skip(_maxEntries)) {
      await _box.delete(entry.videoId);
    }
  }
}
