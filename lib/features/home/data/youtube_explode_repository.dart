import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../../core/youtube/youtube_client.dart';
import 'models/search_item.dart';
import 'youtube_search_repository.dart';

class YoutubeExplodeRepository implements YoutubeSearchRepository {
  YoutubeExplodeRepository({YoutubeExplode? youtubeExplode})
      : _yt = youtubeExplode ?? YoutubeClient.instance;

  final YoutubeExplode _yt;

  /// Cursor kept between pages for infinite scroll.
  SearchList? _cursor;
  bool _hasMore = true;
  String? _lastQuery;

  @override
  bool get hasMore => _hasMore;

  @override
  Future<List<SearchItem>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) throw const SearchFailure('Query is empty');

    _lastQuery = trimmed;
    _cursor = null;
    _hasMore = true;

    return _fetchPage(trimmed);
  }

  @override
  Future<List<SearchItem>> searchNextPage() async {
    if (!_hasMore || _lastQuery == null) return const [];
    return _fetchPage(_lastQuery!);
  }

  Future<List<SearchItem>> _fetchPage(String query) async {
    // --- searchContent path (mixed results + cursor) ---
    try {
      late SearchList page;
      if (_cursor == null) {
        page = await _yt.search.searchContent(
          query,
          filter: const SearchFilter(''),
        );
      } else {
        page = await _cursor!.nextPage() as SearchList;
      }

      _cursor = page;
      _hasMore = true; // youtube_explode always has a next page

      final items = <SearchItem>[];
      for (final result in page) {
        switch (result) {
          case SearchVideo(
              :final id,
              :final title,
              :final author,
              :final channelId,
              :final viewCount,
              :final duration,
              :final thumbnails,
              :final uploadDate,
              :final isLive,
            ):
            items.add(
              VideoSearchItem(
                videoId: id.value,
                title: title,
                author: author,
                channelId: channelId,
                viewCount: viewCount,
                durationLabel: duration,
                thumbnailUrl: thumbnails.isNotEmpty
                    ? thumbnails.last.url.toString()
                    : 'https://i.ytimg.com/vi/${id.value}/hqdefault.jpg',
                uploadDateLabel: uploadDate,
                isLive: isLive,
              ),
            );
          case SearchChannel(
              :final id,
              :final name,
              :final description,
              :final videoCount,
              :final thumbnails,
            ):
            items.add(
              ChannelSearchItem(
                channelId: id.value,
                name: name,
                description: description,
                videoCount: videoCount,
                thumbnailUrl:
                    thumbnails.isNotEmpty ? thumbnails.last.url.toString() : '',
              ),
            );
          case SearchPlaylist():
            continue;
        }
      }

      if (items.isNotEmpty) return items;
    } catch (e) {
      debugPrint(
        '[YoutubeExplodeRepository] searchContent page failed: $e, trying fallback',
      );
      _cursor = null;
    }

    // --- Fallback: getVideos path (only first page) ---
    try {
      final videoList = await _yt.search.search(query);
      _hasMore = false; // fallback doesn't support pagination
      return videoList.map((v) {
        return VideoSearchItem(
          videoId: v.id.value,
          title: v.title,
          author: v.author,
          channelId: v.channelId.value,
          viewCount: v.engagement.viewCount,
          durationLabel: v.duration != null
              ? '${v.duration!.inMinutes}:${(v.duration!.inSeconds % 60).toString().padLeft(2, '0')}'
              : '',
          thumbnailUrl: v.thumbnails.highResUrl.isNotEmpty
              ? v.thumbnails.highResUrl
              : 'https://i.ytimg.com/vi/${v.id.value}/hqdefault.jpg',
          uploadDateLabel: v.uploadDate != null
              ? '${v.uploadDate!.day}/${v.uploadDate!.month}/${v.uploadDate!.year}'
              : null,
          isLive: v.isLive,
        );
      }).toList();
    } catch (fallbackError) {
      _hasMore = false;
      debugPrint(
        '[YoutubeExplodeRepository] Fallback search failed: $fallbackError',
      );
      throw SearchFailure(fallbackError.toString());
    }
  }

  void dispose() {
    // Don't close singleton YoutubeClient.instance
  }
}
