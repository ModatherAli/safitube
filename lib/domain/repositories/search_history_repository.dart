/// The most recent search queries, persisted locally.
abstract class SearchHistoryRepository {
  Future<List<String>> read();

  /// Adds [query] to the front, de-duplicated case-insensitively.
  Future<void> add(String query);

  Future<void> remove(String query);

  Future<void> clear();
}
