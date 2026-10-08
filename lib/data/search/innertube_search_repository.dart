import 'dart:convert';

import '../../core/errors/app_failure.dart';
import '../../core/network/innertube_json.dart';
import '../../core/network/response_cache.dart';
import '../../core/network/youtube_http.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/search_item.dart';
import '../../domain/repositories/search_repository.dart';

/// Merged InnerTube search (videos + channels + playlists in one request).
///
/// Stateless per call: the caller passes the continuation token back for the
/// next page, so a query switch can never corrupt pagination state. First
/// pages are cached briefly — repeat searches for the same query within a
/// few minutes (e.g. returning to a previous search) hit the cache instead
/// of YouTube.
class InnertubeSearchRepository implements SearchRepository {
  InnertubeSearchRepository({YoutubeHttp? http, ResponseCache? cache})
    : _http = http ?? YoutubeHttp(),
      _cache = cache ?? ResponseCache();

  final YoutubeHttp _http;
  final ResponseCache _cache;

  static const _pageTtl = Duration(minutes: 5);

  @override
  Future<SearchPage> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const SearchPage(items: []);
    }

    final cacheKey = 'search/page/${trimmed.toLowerCase()}';
    final cached = _cache.get<SearchPage>(cacheKey);
    if (cached != null) return cached;

    final page = await _fetchPage(
      query: trimmed,
      token: null,
    );
    if (page.continuationToken == null || page.items.isNotEmpty) {
      _cache.set(cacheKey, page, ttl: _pageTtl);
    }
    return page;
  }

  @override
  Future<SearchPage> nextPage({
    required String query,
    required String token,
  }) {
    return _fetchPage(query: query.trim(), token: token);
  }

  Future<SearchPage> _fetchPage({
    required String query,
    required String? token,
  }) async {
    final body = {
      ...Innertube.webContext(),
      if (token == null) 'query': query,
    };
    final uri = Uri.parse(
      'https://www.youtube.com/youtubei/v1/search?key=${Innertube.webApiKey}'
      '${token == null ? '' : '&continuation=${Uri.encodeComponent(token)}'}',
    );

    final raw = await _http.postJson(
      uri,
      headers: {
        ...Innertube.browserHeaders(),
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );
    final data = raw as Map<String, dynamic>;

    final contents = _responseContents(data);
    if (contents == null) {
      // Neither the initial-response nor the continuation shape was found —
      // a layout change or bot check, not an empty result set.
      throw const AppFailure(FailureKind.upstream, AppFailure.upstreamMessage);
    }

    final items = _parseResults(contents);
    final continuationToken = _extractContinuationToken(contents);
    return SearchPage(items: items, continuationToken: continuationToken);
  }

  static List<dynamic>? _responseContents(Map<String, dynamic> data) {
    final initial =
        data['contents']?['twoColumnSearchResultsRenderer']?['primaryContents']?['sectionListRenderer']?['contents']
            as List<dynamic>?;
    if (initial != null) return initial;
    final commands = data['onResponseReceivedCommands'] as List<dynamic>?;
    if (commands == null || commands.isEmpty) return null;
    return commands.firstOrNull?['appendContinuationItemsAction']?['continuationItems']
        as List<dynamic>?;
  }

  List<SearchItem> _parseResults(List<dynamic> contents) {
    final items = <SearchItem>[];

    for (final section in contents) {
      final itemSection =
          section['itemSectionRenderer']?['contents'] as List<dynamic>?;
      if (itemSection == null) continue;

      for (final rawItem in itemSection) {
        final item = rawItem as Map<String, dynamic>?;
        if (item == null) continue;

        if (item['videoRenderer'] case final Map videoRenderer?) {
          final parsed = _parseVideo(Map<String, dynamic>.from(videoRenderer));
          if (parsed != null) items.add(parsed);
        } else if (item['channelRenderer'] case final Map channelRenderer?) {
          final parsed = _parseChannel(
            Map<String, dynamic>.from(channelRenderer),
          );
          if (parsed != null) items.add(parsed);
        } else if (item['playlistRenderer'] case final Map playlistRenderer?) {
          final parsed = _parsePlaylist(
            Map<String, dynamic>.from(playlistRenderer),
          );
          if (parsed != null) items.add(parsed);
        }
      }
    }

    return items;
  }

  VideoSearchItem? _parseVideo(Map<String, dynamic> renderer) {
    final videoId = renderer['videoId'] as String?;
    if (videoId == null || videoId.isEmpty) return null;

    final title = innertubeRunsText(renderer['title']);
    final author = innertubeRunsText(renderer['ownerText']);

    final viewCountText = innertubeSimpleText(renderer['viewCountText']);
    final viewCount =
        parseCompactCount(viewCountText, fallback: 0) ?? 0;

    final durationLabel = innertubeSimpleText(renderer['lengthText']) ?? '';

    String thumbnailUrl = '';
    final thumbnails = renderer['thumbnail']?['thumbnails'] as List<dynamic>?;
    if (thumbnails != null && thumbnails.isNotEmpty) {
      thumbnailUrl = thumbnails.last['url'] as String? ?? '';
    }

    final uploadDateLabel = innertubeSimpleText(renderer['publishedTimeText']);
    final isLive = (viewCountText ?? '').toLowerCase().contains('watching');

    final navEndpoint =
        renderer['ownerText']?['runs']?[0]?['navigationEndpoint'] ??
        renderer['ownerText']?['navigationEndpoint'];
    final channelId =
        navEndpoint?['browseEndpoint']?['browseId'] as String? ?? '';

    return VideoSearchItem(
      videoId: videoId,
      title: title,
      author: author,
      channelId: channelId,
      viewCount: viewCount,
      durationLabel: durationLabel,
      thumbnailUrl: thumbnailUrl,
      uploadDateLabel: uploadDateLabel,
      isLive: isLive,
    );
  }

  ChannelSearchItem? _parseChannel(Map<String, dynamic> renderer) {
    final channelId = renderer['channelId'] as String?;
    if (channelId == null || channelId.isEmpty) return null;

    final name = innertubeSimpleText(renderer['title']) ?? '';
    final description = innertubeRunsText(renderer['descriptionSnippet']);
    final videoCount =
        parseCompactCount(innertubeRunsText(renderer['videoCountText'])) ?? -1;

    String thumbnailUrl = '';
    final thumbnails = renderer['thumbnail']?['thumbnails'] as List<dynamic>?;
    if (thumbnails != null && thumbnails.isNotEmpty) {
      final url = thumbnails.last['url'] as String? ?? '';
      thumbnailUrl = url.startsWith('//') ? 'https:$url' : url;
    }

    return ChannelSearchItem(
      channelId: channelId,
      name: name,
      description: description,
      videoCount: videoCount,
      thumbnailUrl: thumbnailUrl,
    );
  }

  PlaylistSearchItem? _parsePlaylist(Map<String, dynamic> renderer) {
    final playlistId = renderer['playlistId'] as String?;
    if (playlistId == null || playlistId.isEmpty) return null;

    final title = innertubeSimpleText(renderer['title']) ?? '';
    final author = innertubeRunsText(renderer['shortBylineText']);
    final videoCountLabel =
        innertubeSimpleText(renderer['videoCountText']) ?? '';

    String thumbnailUrl = '';
    final thumbnails =
        renderer['thumbnailRenderer']?['playlistVideoThumbnailRenderer']?['thumbnail']?['thumbnails'] ??
        renderer['thumbnails'] as List<dynamic>? ??
        const [];
    if (thumbnails is List && thumbnails.isNotEmpty) {
      thumbnailUrl = (thumbnails.last as Map)['url'] as String? ?? '';
    }
    if (thumbnailUrl.startsWith('//')) {
      thumbnailUrl = 'https:$thumbnailUrl';
    }

    return PlaylistSearchItem(
      playlistId: playlistId,
      title: title,
      author: author,
      videoCountLabel: videoCountLabel,
      thumbnailUrl: thumbnailUrl,
    );
  }

  static String? _extractContinuationToken(List<dynamic> contents) {
    for (final section in contents) {
      final continuation =
          section['continuationItemRenderer']?['continuationEndpoint']?['continuationCommand']?['token']
              as String?;
      if (continuation != null && continuation.isNotEmpty) {
        return continuation;
      }
    }
    return null;
  }
}
