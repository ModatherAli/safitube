import '../entities/playlist.dart';

/// One page of playlist videos plus the token for the following page
/// (null when the playlist is exhausted).
class PlaylistPage {
  const PlaylistPage({required this.items, this.continuationToken});

  final List<PlaylistVideoItem> items;
  final String? continuationToken;

  bool get hasMore => continuationToken != null;
}

abstract class PlaylistRepository {
  Future<PlaylistDetail> getPlaylist(String playlistId);

  /// Next page of playlist videos after the last page served for
  /// [playlistId]. The repository owns the per-playlist page cursor;
  /// callers only need to stop when [PlaylistPage.hasMore] is false.
  Future<PlaylistPage> fetchNextPage({required String playlistId});
}
