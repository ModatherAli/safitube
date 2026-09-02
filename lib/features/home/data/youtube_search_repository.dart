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

/// Maps low-level errors to user-facing search messages.
String friendlySearchError(Object error) {
  if (error is SearchFailure) return error.message;
  final text = error.toString();
  if (text.contains('TimeoutException')) {
    return 'The search timed out. Check your connection and try again.';
  }
  if (text.contains('SocketException') || text.contains('ClientException')) {
    return 'Network error — check your connection and try again.';
  }
  return 'Something went wrong. Please try again.';
}
