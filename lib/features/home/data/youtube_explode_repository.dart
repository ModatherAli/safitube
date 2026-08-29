import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import 'models/search_item.dart';
import 'youtube_search_repository.dart';

class YoutubeExplodeRepository implements YoutubeSearchRepository {
  YoutubeExplodeRepository({YoutubeExplode? youtubeExplode})
      : _yt = youtubeExplode ?? YoutubeExplode();

  final YoutubeExplode _yt;

  @override
  Future<List<SearchItem>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      throw const SearchFailure('Query is empty');
    }

    try {
      // Mixed results: videos + channels + playlists.
      // Use empty filter to get all types (video/channel/playlist).
      final searchList = await _yt.search.searchContent(
        trimmed,
        filter: const SearchFilter(''),
      );

      final items = <SearchItem>[];
      for (final result in searchList) {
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
                    : 'https://img.youtube.com/vi/${id.value}/hqdefault.jpg',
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
                thumbnailUrl: thumbnails.isNotEmpty
                    ? thumbnails.last.url.toString()
                    : '',
              ),
            );
          case SearchPlaylist():
            // Ignore playlists for now to keep mixed list = videos+channels.
            // Could map to VideoSearchItem if needed in future.
            continue;
        }
      }

      return items;
    } catch (e) {
      // youtube_explode throws YoutubeExplodeException / network errors
      debugPrint('[YoutubeExplodeRepository.search] Failed for "$query": $e');
      throw SearchFailure(e.toString());
    }
  }

  void dispose() => _yt.close();
}
