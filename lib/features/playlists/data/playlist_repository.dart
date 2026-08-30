import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as httpapp;

import 'models/playlist_detail.dart';

abstract class PlaylistRepository {
  Future<PlaylistDetail> getPlaylist(String playlistId);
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
      final res = await _http.get(
        Uri.parse('https://www.youtube.com/playlist?list=$playlistId&hl=en'),
        headers: _headers,
      );

      final data = _extractInitialData(res.body);
      if (data == null) {
        throw const PlaylistFailure('Could not parse playlist page');
      }

      return _parsePlaylist(playlistId, data);
    } catch (e) {
      debugPrint('[PlaylistRepository.getPlaylist] Failed for $playlistId: $e');
      if (e is PlaylistFailure) rethrow;
      throw PlaylistFailure(e.toString());
    }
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
    final header =
        data['header']?['playlistHeaderRenderer'] as Map<String, dynamic>?;

    final title = _simpleText(header?['title']) ?? '';
    final author = _runsText(header?['ownerText']);
    final videoCountLabel = _runsText(header?['numVideosText']);
    final description = _runsText(header?['descriptionText']);

    String thumbnailUrl = '';
    final thumbSources =
        header?['thumbnailRenderer']?['playlistVideoThumbnailRenderer']?['thumbnail']?['thumbnails'] ??
        header?['thumbnailRenderer']?['playlistCustomThumbnailRenderer']?['thumbnail']?['thumbnails'] ??
        const [];
    if (thumbSources is List && thumbSources.isNotEmpty) {
      thumbnailUrl = (thumbSources.last as Map)['url'] as String? ?? '';
    }

    final videos = <PlaylistVideoItem>[];
    final tabs =
        data['contents']?['twoColumnBrowseResultsRenderer']?['tabs']
            as List<dynamic>?;
    if (tabs != null) {
      for (final tab in tabs) {
        final contents =
            tab['tabRenderer']?['content']?['sectionListRenderer']?['contents']
                as List<dynamic>?;
        if (contents == null) continue;

        for (final section in contents) {
          final itemSection =
              section['itemSectionRenderer']?['contents'] as List<dynamic>?;
          if (itemSection == null) continue;

          for (final item in itemSection) {
            final listRenderer =
                item['playlistVideoListRenderer']?['contents']
                    as List<dynamic>?;
            if (listRenderer == null) continue;
            for (final raw in listRenderer) {
              final parsed = _parseVideoItem(raw);
              if (parsed != null) videos.add(parsed);
            }
          }
        }
      }
    }

    return PlaylistDetail(
      playlistId: playlistId,
      title: title,
      author: author,
      videoCountLabel: videoCountLabel,
      thumbnailUrl: thumbnailUrl,
      description: description,
      videos: videos,
    );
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

  void dispose() {
    _http.close();
  }
}
