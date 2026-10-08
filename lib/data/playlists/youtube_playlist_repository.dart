import 'package:youtube_explode_dart/youtube_explode_dart.dart';
// Direct import of a pinned youtube_explode internal: the public API exposes
// no page-by-page playlist pagination, and PlaylistClient.getVideos would
// eagerly drain every continuation. Version is locked in pubspec.lock.
// ignore: implementation_imports
import 'package:youtube_explode_dart/src/reverse_engineering/pages/playlist_page.dart' as ytpage;

import '../../core/errors/app_failure.dart';
import '../../core/network/youtube_http.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/thumbnails.dart';
import '../../domain/entities/playlist.dart';
import '../../domain/repositories/playlist_repository.dart';

/// Playlist data via youtube_explode's maintained `PlaylistPage` parser,
/// driven page-by-page so pagination stays under the caller's control
/// (the library's own `getVideos` stream drains every continuation eagerly,
/// which can mean dozens of requests for one open of a long playlist).
///
/// Continuation requests need the previous page's visitor data and token,
/// so the repository keeps one page cursor per playlist. Cursors live for
/// the app session; re-opening a playlist after eviction simply restarts
/// from page one (the bloc de-duplicates items).
class YoutubePlaylistRepository implements PlaylistRepository {
  YoutubePlaylistRepository({YoutubeHttpClient? httpClient})
    : _httpClient = httpClient ?? YoutubeHttpClient();

  final YoutubeHttpClient _httpClient;
  final Map<String, ytpage.PlaylistPage> _cursors = {};

  @override
  Future<PlaylistDetail> getPlaylist(String playlistId) async {
    try {
      final page = await ytpage.PlaylistPage.get(_httpClient, playlistId).timeout(
        const Duration(seconds: 20),
      );
      _cursors[playlistId] = page;

      final videos = page.videos
          .toList(growable: false)
          .asMap()
          .entries
          .map((e) => _mapVideo(e.value, e.key))
          .whereType<PlaylistVideoItem>()
          .toList(growable: false);

      return PlaylistDetail(
        playlistId: playlistId,
        title: page.title ?? '',
        author: page.author ?? '',
        videoCountLabel: page.videoCount != null
            ? '${page.videoCount} videos'
            : '',
        thumbnailUrl: videos.isNotEmpty
            ? videoThumbnail(videos.first.videoId)
            : '',
        description: page.description ?? '',
        videos: videos,
        // ignore: invalid_use_of_internal_member, implementation_imports
        continuationToken: page.initialData.continuationToken,
      );
    } on YoutubeExplodeException catch (e, st) {
      YoutubeHttp.log('PlaylistRepository', 'getPlaylist: $e');
      throw AppFailure.from(e, cause: st);
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      YoutubeHttp.log('PlaylistRepository', 'getPlaylist($playlistId): $e');
      throw AppFailure.from(e, cause: st);
    }
  }

  @override
  Future<PlaylistPage> fetchNextPage({required String playlistId}) async {
    final cursor = _cursors[playlistId];
    if (cursor == null) {
      // No cursor (session evicted) — treat as page 1 again.
      final detail = await getPlaylist(playlistId);
      return PlaylistPage(
        items: detail.videos,
        continuationToken: detail.continuationToken,
      );
    }

    try {
      final next = await cursor.nextPage(_httpClient).timeout(
        const Duration(seconds: 20),
      );
      if (next == null) {
        _cursors.remove(playlistId);
        return const PlaylistPage(items: []);
      }
      _cursors[playlistId] = next;

      final items = next.videos
          .toList(growable: false)
          .asMap()
          .entries
          .map((e) => _mapVideo(e.value, e.key))
          .whereType<PlaylistVideoItem>()
          .toList(growable: false);
      return PlaylistPage(
        items: items,
        // ignore: invalid_use_of_internal_member
        continuationToken: next.initialData.continuationToken,
      );
    } on YoutubeExplodeException catch (e, st) {
      YoutubeHttp.log('PlaylistRepository', 'fetchNextPage: $e');
      throw AppFailure.from(e, cause: st);
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      YoutubeHttp.log('PlaylistRepository', 'fetchNextPage($playlistId): $e');
      throw AppFailure.from(e, cause: st);
    }
  }

  PlaylistVideoItem? _mapVideo(dynamic video, int position) {
    final videoId = video.id as String?;
    if (videoId == null || videoId.isEmpty) return null;

    final duration = video.duration as Duration?;
    return PlaylistVideoItem(
      videoId: videoId,
      title: video.title as String? ?? '',
      author: video.author as String? ?? '',
      thumbnailUrl: videoThumbnail(videoId),
      durationLabel: duration != null ? formatDuration(duration) : '',
      viewCountLabel: (video.viewCount as int?) != null
          ? compactViews(video.viewCount as int)
          : '',
      uploadDateLabel: video.uploadDateRaw as String? ?? '',
      position: position,
      isLive: duration == null,
    );
  }
}
