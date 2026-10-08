import '../entities/search_item.dart';

/// One page of search results plus the token for the following page.
///
/// Pagination state lives in the caller (the bloc's state), not in the
/// repository — the previous mutable-repository design made stale
/// continuations overwrite fresh queries.
class SearchPage {
  const SearchPage({required this.items, this.continuationToken});

  final List<SearchItem> items;
  final String? continuationToken;

  bool get hasMore => continuationToken != null;
}

/// Merged YouTube search (videos, channels, playlists in one request).
abstract class SearchRepository {
  Future<SearchPage> search(String query);

  /// Next page for [query] via its continuation [token].
  Future<SearchPage> nextPage({required String query, required String token});
}
