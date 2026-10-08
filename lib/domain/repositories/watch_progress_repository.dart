import '../entities/watch_progress.dart';

/// Persisted playback positions, keyed by video id.
abstract class WatchProgressRepository {
  Future<WatchProgress?> get(String videoId);

  Future<void> put(WatchProgress progress);

  Future<List<WatchProgress>> loadAll();

  Future<void> remove(String videoId);
}
