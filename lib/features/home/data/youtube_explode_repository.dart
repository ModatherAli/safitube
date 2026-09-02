import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as httpapp;

import 'models/search_item.dart';
import 'youtube_search_repository.dart';

class YoutubeExplodeRepository implements YoutubeSearchRepository {
  YoutubeExplodeRepository({httpapp.Client? httpClient})
    : _http = httpClient ?? httpapp.Client();

  final httpapp.Client _http;

  static const _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  /// Continuation token kept between pages for infinite scroll.
  String? _continuationToken;
  bool _hasMore = true;
  String? _lastQuery;

  @override
  bool get hasMore => _hasMore;

  @override
  Future<List<SearchItem>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) throw const SearchFailure('Query is empty');

    _lastQuery = trimmed;
    _continuationToken = null;
    _hasMore = true;

    return _fetchPage(trimmed);
  }

  @override
  Future<List<SearchItem>> searchNextPage() async {
    if (!_hasMore || _lastQuery == null) return const [];
    return _fetchPage(_lastQuery!);
  }

  Future<List<SearchItem>> _fetchPage(String query) async {
    // Build the continuation request body when we have a token.
    final Map<String, dynamic> body;
    final Uri uri;
    if (_continuationToken == null) {
      uri = Uri.parse(
        'https://www.youtube.com/youtubei/v1/search?key=AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8',
      );
      body = {
        'context': {
          'client': {
            'clientName': 'WEB',
            'clientVersion': '2.20250620.01.00',
            'hl': 'en',
            'gl': 'US',
            'theme': 'CLASSIC',
          },
        },
        'query': query,
      };
    } else {
      uri = Uri.parse(
        'https://www.youtube.com/youtubei/v1/search?key=AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8&continuation=${Uri.encodeComponent(_continuationToken!)}',
      );
      body = {
        'context': {
          'client': {
            'clientName': 'WEB',
            'clientVersion': '2.20250620.01.00',
            'hl': 'en',
            'gl': 'US',
            'theme': 'CLASSIC',
          },
        },
      };
    }

    final res = await _http
        .post(
          uri,
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));

    final Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[YoutubeExplodeRepository] JSON decode failed: $e');
      throw SearchFailure('Could not parse search response');
    }

    final items = _parseResults(data);

    // Continuation token for the next page.
    _continuationToken = _extractContinuationToken(data);
    _hasMore = _continuationToken != null;

    if (items.isNotEmpty || _continuationToken != null) return items;
    throw const SearchFailure('No results found');
  }

  List<SearchItem> _parseResults(Map<String, dynamic> data) {
    final items = <SearchItem>[];

    final contents =
        data['contents']?['twoColumnSearchResultsRenderer']?['primaryContents']?['sectionListRenderer']?['contents'] ??
        data['onResponseReceivedCommands']?[0]?['appendContinuationItemsAction']?['continuationItems'] ??
        const [];

    for (final section in (contents as List<dynamic>? ?? const [])) {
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

    final title = _runsText(renderer['title']);
    final author = _runsText(renderer['ownerText']);

    final viewCountText = _simpleText(renderer['viewCountText']);
    final viewCount = _parseViewCount(viewCountText);

    final durationLabel = _simpleText(renderer['lengthText']) ?? '';

    String thumbnailUrl = '';
    final thumbnails = renderer['thumbnail']?['thumbnails'] as List<dynamic>?;
    if (thumbnails != null && thumbnails.isNotEmpty) {
      thumbnailUrl = thumbnails.last['url'] as String? ?? '';
    }
    if (thumbnailUrl.isEmpty) {
      thumbnailUrl = 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';
    }

    final uploadDateLabel = _simpleText(renderer['publishedTimeText']);
    final isLive = (viewCountText ?? '').toLowerCase().contains('watching');

    final navEndpoint =
        renderer['ownerText']?['runs']?[0]?['navigationEndpoint'] ??
        renderer['ownerText']?['navigationEndpoint'];
    final channelId = _extractChannelId(navEndpoint);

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

    final name = _simpleText(renderer['title']) ?? '';
    final description = _runsText(renderer['descriptionSnippet']);
    final videoCount = _parseCount(_runsText(renderer['videoCountText']));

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

    final title = _simpleText(renderer['title']) ?? '';
    final author = _runsText(renderer['shortBylineText']);
    final videoCountLabel = _simpleText(renderer['videoCountText']) ?? '';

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

  String? _extractContinuationToken(Map<String, dynamic> data) {
    final contents =
        data['contents']?['twoColumnSearchResultsRenderer']?['primaryContents']?['sectionListRenderer']?['contents'] ??
        data['onResponseReceivedCommands']?[0]?['appendContinuationItemsAction']?['continuationItems'] ??
        const [];

    for (final section in (contents as List<dynamic>? ?? const [])) {
      final continuation =
          section['continuationItemRenderer']?['continuationEndpoint']?['continuationCommand']?['token']
              as String?;
      if (continuation != null && continuation.isNotEmpty) {
        return continuation;
      }
    }
    return null;
  }

  String _runsText(dynamic node) {
    if (node == null) return '';
    if (node['runs'] case final List runs?) {
      return runs.map((r) => r['text'] ?? '').join();
    }
    return node['simpleText'] as String? ?? '';
  }

  String? _simpleText(dynamic node) {
    if (node == null) return null;
    return node['simpleText'] as String? ?? _runsText(node);
  }

  String _extractChannelId(dynamic navEndpoint) {
    if (navEndpoint == null) return '';
    final browse = navEndpoint['browseEndpoint']?['browseId'] as String?;
    if (browse != null) return browse;
    return '';
  }

  int _parseViewCount(String? text) {
    if (text == null) return 0;
    return _parseCompactNumber(text) ?? 0;
  }

  int _parseCount(String? text) {
    if (text == null) return -1;
    return _parseCompactNumber(text) ?? -1;
  }

  /// Parses view/count labels into an absolute number.
  ///
  /// Handles both compact formats ("932K views", "7M views", "1.2B views")
  /// and comma-grouped full numbers ("932,000 views", "7,012,345 views").
  /// Returns null when no number is found (e.g. "No views" -> handled by caller).
  int? _parseCompactNumber(String text) {
    // Strip thousand separators so "932,000" is not misread as "932".
    final normalized = text.replaceAll(',', '');
    final match = RegExp(r'([\d.]+)\s*([KMB])?').firstMatch(normalized);
    if (match == null) return null;
    final numVal = double.tryParse(match.group(1) ?? '');
    if (numVal == null) return null;
    final unit = match.group(2)?.toUpperCase();
    if (unit == 'K') return (numVal * 1000).toInt();
    if (unit == 'M') return (numVal * 1000000).toInt();
    if (unit == 'B') return (numVal * 1000000000).toInt();
    return numVal.toInt();
  }

  void dispose() {
    _http.close();
    // Don't close singleton YoutubeClient.instance
  }
}
