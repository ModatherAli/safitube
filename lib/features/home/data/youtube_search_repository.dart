import 'models/search_item.dart';

abstract class YoutubeSearchRepository {
  Future<List<SearchItem>> search(String query);
  Future<List<SearchItem>> searchNextPage();
  bool get hasMore;
}

class SearchFailure implements Exception {
  const SearchFailure(this.message);
  final String message;

  @override
  String toString() => 'SearchFailure: $message';
}
