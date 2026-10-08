import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../../domain/entities/saved_video.dart';
import '../../domain/repositories/watch_later_repository.dart';

/// Hive-backed Watch Later store. Newest-first; corrupt records are dropped
/// individually so one bad write can never erase the list.
class HiveWatchLaterRepository implements WatchLaterRepository {
  HiveWatchLaterRepository({Box<Map>? box}) : _box = box ?? _defaultBox();

  static const boxName = 'saved_videos';

  final Box<Map> _box;

  static Box<Map> _defaultBox() => Hive.box<Map>(boxName);

  @override
  Future<List<SavedVideo>> loadAll() async {
    final videos = <SavedVideo>[];
    for (final key in _box.keys.toList()) {
      final value = _box.get(key);
      if (value == null) continue;
      try {
        final video = SavedVideo.fromJson(value);
        if (video.videoId.isEmpty) continue;
        videos.add(video);
      } catch (e) {
        await _box.delete(key);
      }
    }
    videos.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return videos;
  }

  @override
  Future<void> add(SavedVideo video) async {
    // Re-adding moves the entry to the top (same key put).
    await _box.put(video.videoId, video.toJson());
  }

  @override
  Future<void> remove(String videoId) async {
    await _box.delete(videoId);
  }

  @override
  Future<bool> contains(String videoId) async {
    return _box.containsKey(videoId);
  }
}
