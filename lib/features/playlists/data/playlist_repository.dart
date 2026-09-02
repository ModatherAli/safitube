import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as httpapp;

import 'models/playlist_detail.dart';

/// One page of playlist videos plus the token for the following page
/// (null when the playlist is exhausted).
class PlaylistPage {
  const PlaylistPage({required this.items, this.continuationToken});
  final List<PlaylistVideoItem> items;
  final String? continuationToken;
}

abstract class PlaylistRepository {
  Future<PlaylistDetail> getPlaylist(String playlistId);

  /// Next page of playlist videos via a continuation token.
  Future<PlaylistPage> fetchNextPage({
    required String playlistId,
    required String token,
  });

  /// Releases the underlying HTTP client.
  void dispose();
}

class PlaylistFailure implements Exception {
  const PlaylistFailure(this.message);
  final String message;
  @override
  String toString() => 'PlaylistFailure: $message';
}

class YoutubeExplodePlaylistRepository implements PlaylistRepository {
  YoutubeExplodePlaylistRepository({httpapp.Client? httpClient})
    : _http = httpClient ?? httpapp.Client();

  final httpapp.Client _http;

  static const _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  @override
  Future<PlaylistDetail> getPlaylist(String playlistId) async {
    try {
      final res = await _http
          .get(
            Uri.parse('https://www.youtube.com/playlist?list=$playlistId&hl=en'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 20));

      final data = _extractInitialData(res.body);
      if (data == null) {
        throw const PlaylistFailure('Could not parse playlist page');
      }

      return _parsePlaylist(playlistId, data);
    } catch (e) {
      debugPrint('[PlaylistRepository.getPlaylist] Failed for $playlistId: $e');
      if (e is PlaylistFailure) rethrow;
      throw PlaylistFailure(_friendlyMessage(e));
    }
  }

  @override
  Future<PlaylistPage> fetchNextPage({
    required String playlistId,
    required String token,
  }) async {
    try {
      final res = await _http
          .post(
            Uri.parse(
              'https://www.youtube.com/youtubei/v1/browse?key=AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8&continuation=${Uri.encodeComponent(token)}',
            ),
            headers: {..._headers, 'Content-Type': 'application/json'},
            body: jsonEncode({
              'context': {
                'client': {
                  'clientName': 'WEB',
                  'clientVersion': '2.20250620.01.00',
                  'hl': 'en',
                  'gl': 'US',
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 20));

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final actions = data['onResponseReceivedActions'] as List<dynamic>?;
      dynamic items;
      for (final a in (actions ?? const [])) {
        items =
            a['appendContinuationItemsAction']?['continuationItems'] ??
            a['reloadContinuationItemsCommand']?['continuationItems'];
        if (items != null) break;
      }
      if (items == null) return const PlaylistPage(items: []);

      final page = _collectVideos(items, <String>{}, 0);
      return PlaylistPage(
        items: page.items,
        continuationToken: page.continuationToken,
      );
    } catch (e) {
      debugPrint('[PlaylistRepository.fetchNextPage] Failed: $e');
      // Propagate so the bloc can keep the token and let the user retry
      // instead of silently treating the failure as end-of-list.
      throw PlaylistFailure(_friendlyMessage(e));
    }
  }

  static String _friendlyMessage(Object e) {
    if (e is TimeoutException) return 'The request timed out. Check your connection and try again.';
    return e.toString();
  }

  Map<String, dynamic>? _extractInitialData(String html) {
    final match =
        RegExp(
          r'var ytInitialData\s*=\s*(\{.+?\});</script>',
          dotAll: true,
        ).firstMatch(html) ??
        RegExp(
          r'window\["ytInitialData"\]\s*=\s*(\{.+?\});</script>',
          dotAll: true,
        ).firstMatch(html);

    if (match == null) return null;
    try {
      return jsonDecode(match.group(1)!) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[PlaylistRepository] JSON decode failed: $e');
      return null;
    }
  }

  PlaylistDetail _parsePlaylist(String playlistId, Map<String, dynamic> data) {
    // ── Header ────────────────────────────────────────────────────────────
    // New layout (2024+): pageHeaderRenderer > pageHeaderViewModel.
    // Old layout: playlistHeaderRenderer.
    final phvm =
        data['header']?['pageHeaderRenderer']?['content']?['pageHeaderViewModel']
            as Map<String, dynamic>?;
    final header =
        data['header']?['playlistHeaderRenderer'] as Map<String, dynamic>?;

    String title = '';
    String author = '';
    String videoCountLabel = '';
    String description = '';

    if (phvm != null) {
      title =
          phvm['title']?['dynamicTextViewModel']?['text']?['content']
              as String? ??
          '';

      final metaRows =
          phvm['metadata']?['contentMetadataViewModel']?['metadataRows']
              as List<dynamic>?;
      if (metaRows != null) {
        for (final row in metaRows) {
          final parts = row['metadataParts'] as List<dynamic>? ?? const [];
          for (final p in parts) {
            final t = p['text']?['content'] as String? ?? '';
            if (t.contains(RegExp(r'\d')) &&
                t.toLowerCase().contains('video')) {
              videoCountLabel = t;
            } else if (t.toLowerCase().contains('view')) {
              // keep count label; views are not shown for playlists
            }
          }
        }
      }

      description = _extractText(phvm['description']);
    }

    if (header != null) {
      title = title.isEmpty ? (_simpleText(header['title']) ?? '') : title;
      author = _runsText(header['ownerText']);
      videoCountLabel = videoCountLabel.isEmpty
          ? _runsText(header['numVideosText'])
          : videoCountLabel;
      description = description.isEmpty
          ? _runsText(header['descriptionText'])
          : description;
    }

    String thumbnailUrl = '';
    final thumbSources =
        header?['thumbnailRenderer']?['playlistVideoThumbnailRenderer']?['thumbnail']?['thumbnails'] ??
        header?['thumbnailRenderer']?['playlistCustomThumbnailRenderer']?['thumbnail']?['thumbnails'] ??
        phvm?['heroImage']?['contentImage']?['image']?['sources'] ??
        const [];
    if (thumbSources is List && thumbSources.isNotEmpty) {
      thumbnailUrl = (thumbSources.last as Map)['url'] as String? ?? '';
    }

    // ── Videos ────────────────────────────────────────────────────────────
    // New layout puts videos as lockupViewModel entries directly in the tab's
    // itemSection; the old layout nests playlistVideoRenderer inside
    // playlistVideoListRenderer. Walk the whole tab tree to cover both.
    final videos = <PlaylistVideoItem>[];
    final seen = <String>{};
    final tabs =
        data['contents']?['twoColumnBrowseResultsRenderer']?['tabs']
            as List<dynamic>?;

    String? continuation;
    if (tabs != null) {
      final page = _collectVideos(tabs, seen, videos.length);
      videos.addAll(page.items);
      continuation = page.continuationToken;
    }

    // Fallback thumbnail from the first video.
    if (thumbnailUrl.isEmpty && videos.isNotEmpty) {
      thumbnailUrl = videos.first.thumbnailUrl;
    }

    return PlaylistDetail(
      playlistId: playlistId,
      title: title,
      author: author,
      videoCountLabel: videoCountLabel,
      thumbnailUrl: thumbnailUrl,
      description: description,
      videos: videos,
      continuationToken: continuation,
    );
  }

  /// Result of a recursive video collection pass.
  ({List<PlaylistVideoItem> items, String? continuationToken}) _collectVideos(
    dynamic node,
    Set<String> seen,
    int positionOffset,
  ) {
    final items = <PlaylistVideoItem>[];
    String? continuation;

    void walk(dynamic n, int depth) {
      if (depth > 14) return;
      if (n is Map<String, dynamic>) {
        final parsed = _parseVideoItem(n);
        if (parsed != null && seen.add(parsed.videoId)) {
          items.add(
            PlaylistVideoItem(
              videoId: parsed.videoId,
              title: parsed.title,
              author: parsed.author,
              thumbnailUrl: parsed.thumbnailUrl,
              durationLabel: parsed.durationLabel,
              viewCountLabel: parsed.viewCountLabel,
              uploadDateLabel: parsed.uploadDateLabel,
              position: positionOffset + items.length,
              isLive: parsed.isLive,
            ),
          );
        }

        // Old-style continuation renderer.
        var token =
            n['continuationItemRenderer']?['continuationEndpoint']?['continuationCommand']?['token']
                as String?;

        // New-style continuation renderer (playlist pages 2024+).
        token ??=
            n['continuationItemViewModel']?['continuationCommand']?['innertubeCommand']?['continuationCommand']?['token']
                as String?;

        if (token != null && token.isNotEmpty && continuation == null) {
          continuation = token;
        }

        n.forEach((_, child) => walk(child, depth + 1));
      } else if (n is List) {
        for (final e in n) {
          walk(e, depth);
        }
      }
    }

    walk(node, 0);
    return (items: items, continuationToken: continuation);
  }

  /// Extracts plain text from the various description node shapes.
  String _extractText(dynamic node) {
    if (node == null) return '';
    if (node is String) return node;
    final simple = _simpleText(node);
    if (simple != null && simple.isNotEmpty) return simple;
    // descriptionPreviewViewModel style
    final preview =
        node['descriptionPreviewViewModel']?['description']?['content']
            as String?;
    return preview ?? '';
  }

  PlaylistVideoItem? _parseVideoItem(dynamic raw) {
    final item = raw as Map<String, dynamic>?;
    if (item == null) return null;

    if (item['playlistVideoRenderer'] case final Map renderer?) {
      return _parsePlaylistVideoRenderer(Map<String, dynamic>.from(renderer));
    }
    if (item['lockupViewModel'] case final Map lockup?) {
      return _parseLockupVideo(Map<String, dynamic>.from(lockup));
    }
    return null;
  }

  PlaylistVideoItem? _parsePlaylistVideoRenderer(Map<String, dynamic> r) {
    final videoId = r['videoId'] as String?;
    if (videoId == null || videoId.isEmpty) return null;

    final title = _runsText(r['title']);
    final author = _runsText(r['shortBylineText']);
    final durationLabel = _simpleText(r['lengthText']) ?? '';

    final indexText = _simpleText(r['index']);
    final position =
        int.tryParse(
          RegExp(r'\d+').firstMatch(indexText ?? '')?.group(0) ?? '',
        ) ??
        0;

    String thumbnailUrl = '';
    final thumbnails = r['thumbnail']?['thumbnails'] as List<dynamic>?;
    if (thumbnails != null && thumbnails.isNotEmpty) {
      thumbnailUrl = thumbnails.last['url'] as String? ?? '';
    }
    if (thumbnailUrl.isEmpty) {
      thumbnailUrl = 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';
    }

    final isLive =
        (title.toLowerCase().contains('live')) && durationLabel.isEmpty;
    return PlaylistVideoItem(
      videoId: videoId,
      title: title,
      author: author,
      thumbnailUrl: thumbnailUrl,
      durationLabel: durationLabel,
      position: position,
      isLive: isLive,
    );
  }

  PlaylistVideoItem? _parseLockupVideo(Map<String, dynamic> lockup) {
    final videoId =
        lockup['contentId'] as String? ??
        lockup['rendererContext']?['commandContext']?['onTap']?['innertubeCommand']?['watchEndpoint']?['videoId']
            as String? ??
        '';
    if (videoId.isEmpty) return null;

    final title =
        lockup['metadata']?['lockupMetadataViewModel']?['title']?['content']
            as String? ??
        '';

    final sources =
        lockup['contentImage']?['thumbnailViewModel']?['image']?['sources']
            as List<dynamic>?;
    final thumbnailUrl = sources != null && sources.isNotEmpty
        ? sources.last['url'] as String? ?? ''
        : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

    String duration = '';
    final overlays =
        lockup['contentImage']?['thumbnailViewModel']?['overlays']
            as List<dynamic>?;
    if (overlays != null) {
      for (final o in overlays) {
        final text =
            o['thumbnailOverlayTimeStatusRenderer']?['text']?['content']
                as String? ??
            o['thumbnailOverlayTimeStatusRenderer']?['text']?['simpleText']
                as String? ??
            '';
        if (text.isNotEmpty) {
          duration = text;
          break;
        }
      }
    }

    final metaRows =
        lockup['metadata']?['lockupMetadataViewModel']?['metadata']?['contentMetadataViewModel']?['metadataRows']
            as List<dynamic>?;
    String author = '';
    String views = '';
    String uploadDate = '';
    if (metaRows != null) {
      for (final row in metaRows) {
        final parts = row['metadataParts'] as List<dynamic>?;
        if (parts == null) continue;
        for (final p in parts) {
          final t = p['text']?['content'] as String? ?? '';
          if (author.isEmpty &&
              t.isNotEmpty &&
              !t.toLowerCase().contains('views') &&
              !t.toLowerCase().contains('ago')) {
            author = t;
          } else if (t.toLowerCase().contains('view')) {
            views = t;
          } else if (t.toLowerCase().contains('ago') ||
              t.toLowerCase().contains('stream')) {
            uploadDate = t;
          }
        }
      }
    }

    final isLive = duration.toLowerCase().contains('live');
    return PlaylistVideoItem(
      videoId: videoId,
      title: title,
      author: author,
      thumbnailUrl: thumbnailUrl,
      durationLabel: isLive ? '' : duration,
      viewCountLabel: views,
      uploadDateLabel: uploadDate,
      isLive: isLive,
    );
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

  @override
  void dispose() {
    _http.close();
  }
}
