import '../entities/saved_video.dart';

/// The user's Watch Later list, persisted locally. Newest-first everywhere.
abstract class WatchLaterRepository {
  Future<List<SavedVideo>> loadAll();

  Future<void> add(SavedVideo video);

  Future<void> remove(String videoId);

  Future<bool> contains(String videoId);
}
