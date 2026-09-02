import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../../core/youtube/youtube_client.dart';
import 'models/channel_detail.dart';

abstract class ChannelRepository {
  Future<ChannelDetail> getChannel(String channelId);

  /// First page of a channel's video tab ("videos", "shorts" or "streams").
  Future<ChannelVideoPage> getVideos(String channelId);
  Future<ChannelVideoPage> getShorts(String channelId);
  Future<ChannelVideoPage> getStreams(String channelId);
  Future<ChannelPlaylistPage> getPlaylists(String channelId);

  /// Next page of a video tab via its continuation token. Also used to fetch
  /// a server-sorted page when passed one of the tab's sort chip tokens.
  Future<ChannelVideoPage> fetchVideoPage({required String token});

  /// Next page of the playlists tab via its continuation token.
  Future<ChannelPlaylistPage> fetchPlaylistPage({required String token});

  /// Releases the underlying HTTP client.
  void dispose();
}

class ChannelFailure implements Exception {
  const ChannelFailure(this.message);
  final String message;
  @override
  String toString() => 'ChannelFailure: $message';
}

class YoutubeExplodeChannelRepository implements ChannelRepository {
  YoutubeExplodeChannelRepository({YoutubeExplode? yt, http.Client? httpClient})
    : _yt = yt ?? YoutubeClient.instance,
      _http = httpClient ?? http.Client();

  final YoutubeExplode _yt;
  final http.Client _http;

  static const _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  static String _friendlyMessage(Object e) {
    if (e is TimeoutException) {
      return 'The request timed out. Check your connection and try again.';
    }
    return e.toString();
  }

  /// Releases the underlying HTTP client.
  @override
  void dispose() {
    _http.close();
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
      debugPrint('[ChannelRepository] JSON decode failed: $e');
      return null;
    }
  }

  @override
  Future<ChannelDetail> getChannel(String channelId) async {
    try {
      final res = await _http
          .get(
            Uri.parse('https://www.youtube.com/channel/$channelId?hl=en'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 20));

      final data = _extractInitialData(res.body);
      if (data != null) {
        final phvm =
            data['header']?['pageHeaderRenderer']?['content']?['pageHeaderViewModel']
                as Map<String, dynamic>?;

        if (phvm != null) {
          final title =
              phvm['title']?['dynamicTextViewModel']?['text']?['content']
                  as String? ??
              '';

          // High-res banner
          final bannerSources =
              phvm['banner']?['imageBannerViewModel']?['image']?['sources']
                  as List<dynamic>?;
          final bannerUrl = bannerSources != null && bannerSources.isNotEmpty
              ? bannerSources.last['url'] as String? ?? ''
              : '';

          // High-res logo
          final avatarSources =
              phvm['image']?['decoratedAvatarViewModel']?['avatar']?['avatarViewModel']?['image']?['sources']
                  as List<dynamic>?;
          final logoUrl = avatarSources != null && avatarSources.isNotEmpty
              ? avatarSources.last['url'] as String? ?? ''
              : '';

          // Metadata rows
          String handle = '';
          String subscriberCountLabel = '';
          String videoCountLabel = '';
          int? subscriberCount;

          final metadataRows =
              phvm['metadata']?['contentMetadataViewModel']?['metadataRows']
                  as List<dynamic>?;
          if (metadataRows != null) {
            for (final row in metadataRows) {
              final parts = row['metadataParts'] as List<dynamic>?;
              if (parts != null) {
                for (final part in parts) {
                  final text = part['text']?['content'] as String? ?? '';
                  if (text.startsWith('@')) {
                    handle = text;
                  } else if (text.toLowerCase().contains('subscriber')) {
                    subscriberCountLabel = text;
                    subscriberCount = _parseCount(text);
                  } else if (text.toLowerCase().contains('video')) {
                    videoCountLabel = text;
                  }
                }
              }
            }
          }

          // Description snippet
          final description =
              phvm['description']?['descriptionPreviewViewModel']?['description']?['content']
                  as String? ??
              '';

          // Links
          final links = <ChannelLinkItem>[];
          final linkList =
              phvm['links']?['contentMetadataViewModel']?['metadataRows']
                  as List<dynamic>?;
          if (linkList != null) {
            for (final row in linkList) {
              final parts = row['metadataParts'] as List<dynamic>?;
              if (parts != null) {
                for (final part in parts) {
                  final text = part['text']?['content'] as String? ?? '';
                  final url =
                      part['command']?['innertubeCommand']?['urlEndpoint']?['url']
                          as String? ??
                      '';
                  if (text.isNotEmpty && url.isNotEmpty) {
                    links.add(ChannelLinkItem(title: text, url: url));
                  }
                }
              }
            }
          }

          // Content tabs the channel advertises (Videos / Shorts / Live /
          // Playlists). Drives which tabs appear on the detail screen.
          final availableTabs = _extractAvailableTabs(data);

          return ChannelDetail(
            channelId: channelId,
            title: title,
            handle: handle,
            logoUrl: logoUrl,
            bannerUrl: bannerUrl,
            subscriberCount: subscriberCount,
            subscriberCountLabel: subscriberCountLabel,
            videoCountLabel: videoCountLabel,
            description: description,
            links: links,
            availableTabs: availableTabs,
          );
        }
      }

      // Fallback: youtube_explode standard channel get
      final channel = await _yt.channels.get(channelId);
      return ChannelDetail(
        channelId: channel.id.value,
        title: channel.title,
        logoUrl: channel.logoUrl,
        bannerUrl: channel.bannerUrl,
        subscriberCount: channel.subscribersCount,
        subscriberCountLabel: channel.subscribersCount != null
            ? '${channel.subscribersCount} subscribers'
            : '',
        availableTabs: const ['videos'],
      );
    } catch (e) {
      debugPrint('[ChannelRepository.getChannel] Failed for $channelId: $e');
      throw ChannelFailure(e.toString());
    }
  }

  @override
  Future<ChannelVideoPage> getVideos(String channelId) =>
      _fetchVideoList(channelId, 'videos');

  @override
  Future<ChannelVideoPage> getShorts(String channelId) =>
      _fetchVideoList(channelId, 'shorts');

  @override
  Future<ChannelVideoPage> getStreams(String channelId) =>
      _fetchVideoList(channelId, 'streams');

  @override
  Future<ChannelVideoPage> fetchVideoPage({required String token}) async {
    try {
      final data = await _browseWithContinuation(token);
      final contents = _continuationResponseContents(data);
      if (contents == null) return const ChannelVideoPage();
      return _parseVideoGrid(contents, 'videos');
    } catch (e) {
      debugPrint('[ChannelRepository.fetchVideoPage] Failed: $e');
      // Propagate so the bloc keeps the continuation token and the user can
      // retry instead of the page silently ending.
      throw ChannelFailure(_friendlyMessage(e));
    }
  }

  @override
  Future<ChannelPlaylistPage> fetchPlaylistPage({required String token}) async {
    try {
      final data = await _browseWithContinuation(token);
      final contents = _continuationResponseContents(data);
      if (contents == null) return const ChannelPlaylistPage();
      return _parsePlaylistGrid(contents);
    } catch (e) {
      debugPrint('[ChannelRepository.fetchPlaylistPage] Failed: $e');
      throw ChannelFailure(_friendlyMessage(e));
    }
  }

  Future<ChannelVideoPage> _fetchVideoList(
    String channelId,
    String tabName,
  ) async {
    try {
      final res = await _http
          .get(
            Uri.parse('https://www.youtube.com/channel/$channelId/$tabName?hl=en'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 20));

      final data = _extractInitialData(res.body);
      if (data == null) return const ChannelVideoPage();

      final contents = _selectedTabGridContents(data);
      if (contents == null) return const ChannelVideoPage();

      return _parseVideoGrid(contents, tabName);
    } catch (e) {
      debugPrint(
        '[ChannelRepository._fetchVideoList] Failed for $channelId/$tabName: $e',
      );
      throw ChannelFailure(_friendlyMessage(e));
    }
  }

  /// Contents list of the selected tab's grid in ytInitialData.
  List<dynamic>? _selectedTabGridContents(Map<String, dynamic> data) {
    final tabs =
        data['contents']?['twoColumnBrowseResultsRenderer']?['tabs']
            as List<dynamic>?;
    if (tabs == null) return null;

    final selectedTab = tabs.firstWhere(
      (t) => t['tabRenderer']?['selected'] == true,
      orElse: () => null,
    );
    if (selectedTab == null) return null;

    return selectedTab['tabRenderer']?['content']?['richGridRenderer']?['contents']
            as List<dynamic>? ??
        selectedTab['tabRenderer']?['content']?['sectionListRenderer']?['contents']
            as List<dynamic>?;
  }

  /// Contents list from a browse continuation / sort-chip response.
  List<dynamic>? _continuationResponseContents(Map<String, dynamic> data) {
    final actions = data['onResponseReceivedActions'] as List<dynamic>?;
    if (actions == null) return null;
    for (final action in actions) {
      final items =
          action['appendContinuationItemsAction']?['continuationItems']
              as List<dynamic>? ??
          action['reloadContinuationItemsCommand']?['continuationItems']
              as List<dynamic>?;
      if (items != null) return items;
    }
    return null;
  }

  /// POSTs to the Innertube browse endpoint with a continuation (or sort-chip)
  /// token — same pattern as the search pagination implementation.
  Future<Map<String, dynamic>> _browseWithContinuation(String token) async {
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
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Parses a video grid (initial tab page or continuation response) into
  /// items + sort chips + next-page continuation token.
  ChannelVideoPage _parseVideoGrid(List<dynamic> contents, String tabName) {
    final items = <ChannelVideoItem>[];
    for (final item in contents) {
      if (item is Map<String, dynamic>) {
        final video = _parseVideoItem(item, tabName);
        if (video != null) items.add(video);
      }
    }
    return ChannelVideoPage(
      items: items,
      sortChips: _parseSortChips(contents),
      continuationToken: _extractGridContinuation(contents),
    );
  }

  /// Extracts the next-page token from a grid's trailing continuation item.
  String? _extractGridContinuation(List<dynamic> contents) {
    for (final item in contents) {
      final token =
          item['continuationItemRenderer']?['continuationEndpoint']?['continuationCommand']?['token']
              as String?;
      if (token != null && token.isNotEmpty) return token;
    }
    return null;
  }

  /// Parses the "Latest / Popular / Oldest" filter chip bar if present.
  List<ChannelSortChip> _parseSortChips(List<dynamic> contents) {
    for (final item in contents) {
      if (item is! Map<String, dynamic>) continue;
      final chipBar =
          item['richSectionRenderer']?['content']?['feedFilterChipBarRenderer']?['contents']
              as List<dynamic>? ??
          item['feedFilterChipBarRenderer']?['contents'] as List<dynamic>?;
      if (chipBar == null) continue;

      final chips = <ChannelSortChip>[];
      for (final c in chipBar) {
        final renderer = c['chipCloudChipRenderer'] as Map<String, dynamic>?;
        if (renderer == null) continue;
        final label =
            renderer['text']?['simpleText'] as String? ??
            (renderer['text']?['runs'] as List<dynamic>?)?.firstOrNull?['text']
                as String? ??
            '';
        final token =
            renderer['navigationEndpoint']?['continuationCommand']?['token']
                as String?;
        if (label.isNotEmpty && token != null && token.isNotEmpty) {
          chips.add(ChannelSortChip(label: label, token: token));
        }
      }
      if (chips.isNotEmpty) return chips;
    }
    return const [];
  }

  /// Maps YouTube tab titles from the channel home page to internal tab keys.
  List<String> _extractAvailableTabs(Map<String, dynamic> data) {
    final tabs =
        data['contents']?['twoColumnBrowseResultsRenderer']?['tabs']
            as List<dynamic>?;
    if (tabs == null) return const ['videos'];

    final names = <String>[];
    for (final t in tabs) {
      final title = (t['tabRenderer']?['title'] as String?)?.toLowerCase();
      switch (title) {
        case 'videos':
          names.add('videos');
        case 'shorts':
          names.add('shorts');
        case 'live':
          names.add('streams');
        case 'playlists':
          names.add('playlists');
      }
    }
    return names.isEmpty ? const ['videos'] : names;
  }

  /// Parses one grid entry into a [ChannelVideoItem], supporting all renderer
  /// shapes seen across Videos / Shorts / Live tabs and continuation pages.
  ChannelVideoItem? _parseVideoItem(Map<String, dynamic> item, String tabName) {
    final content =
        item['richItemRenderer']?['content'] as Map<String, dynamic>?;

    final lockup = content?['lockupViewModel'] as Map<String, dynamic>?;
    if (lockup != null) return _parseFromLockup(lockup, tabName);

    final shortsLockup =
        content?['shortsLockupViewModel'] as Map<String, dynamic>?;
    if (shortsLockup != null) return _parseFromShortsLockup(shortsLockup);

    final reel = content?['reelItemRenderer'] as Map<String, dynamic>?;
    if (reel != null) return _parseFromReel(reel);

    final videoRenderer = content?['videoRenderer'] as Map<String, dynamic>?;
    if (videoRenderer != null) {
      return _parseFromVideoRenderer(videoRenderer, tabName);
    }

    final gridVideo = item['gridVideoRenderer'] as Map<String, dynamic>?;
    if (gridVideo != null) return _parseFromVideoRenderer(gridVideo, tabName);

    final directVideo = item['videoRenderer'] as Map<String, dynamic>?;
    if (directVideo != null) {
      return _parseFromVideoRenderer(directVideo, tabName);
    }

    return null;
  }

  ChannelVideoItem _parseFromLockup(
    Map<String, dynamic> lockup,
    String tabName,
  ) {
    final videoId =
        lockup['contentId'] as String? ??
        lockup['rendererContext']?['commandContext']?['onTap']?['innertubeCommand']?['watchEndpoint']?['videoId']
            as String? ??
        lockup['rendererContext']?['commandContext']?['onTap']?['innertubeCommand']?['reelWatchEndpoint']?['videoId']
            as String? ??
        '';

    final title =
        lockup['metadata']?['lockupMetadataViewModel']?['title']?['content']
            as String? ??
        lockup['metadata']?['primaryText']?['content'] as String? ??
        '';

    final sources =
        lockup['contentImage']?['thumbnailViewModel']?['image']?['sources']
            as List<dynamic>?;
    final thumb = sources != null && sources.isNotEmpty
        ? sources.last['url'] as String? ?? ''
        : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

    // Duration / Overlay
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

    // Metadata row (views & upload date)
    String views = '';
    String uploadDate = '';
    final metaRows =
        lockup['metadata']?['lockupMetadataViewModel']?['metadata']?['contentMetadataViewModel']?['metadataRows']
            as List<dynamic>?;
    if (metaRows != null) {
      for (final row in metaRows) {
        final parts = row['metadataParts'] as List<dynamic>?;
        if (parts != null) {
          for (final p in parts) {
            final t = p['text']?['content'] as String? ?? '';
            if (t.toLowerCase().contains('view')) {
              views = t;
            } else if (t.toLowerCase().contains('ago') ||
                t.toLowerCase().contains('streamed')) {
              uploadDate = t;
            }
          }
        }
      }
    }

    return ChannelVideoItem(
      videoId: videoId,
      title: title,
      thumbnailUrl: thumb,
      durationLabel: duration,
      viewCountLabel: views,
      uploadDateLabel: uploadDate,
      viewCount: _parseCount(views),
      publishedAt: _parseRelativeDate(uploadDate),
      isLive: tabName == 'streams' && duration.toLowerCase().contains('live'),
    );
  }

  ChannelVideoItem _parseFromVideoRenderer(
    Map<String, dynamic> vr,
    String tabName,
  ) {
    final videoId = vr['videoId'] as String? ?? '';
    final title =
        vr['title']?['runs']?[0]?['text'] as String? ??
        vr['title']?['simpleText'] as String? ??
        '';
    final duration =
        vr['thumbnailOverlays']?[0]?['thumbnailOverlayTimeStatusRenderer']?['text']?['simpleText']
            as String? ??
        '';
    final views = vr['viewCountText']?['simpleText'] as String? ?? '';
    final uploadDate = vr['publishedTimeText']?['simpleText'] as String? ?? '';

    return ChannelVideoItem(
      videoId: videoId,
      title: title,
      thumbnailUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
      durationLabel: duration,
      viewCountLabel: views,
      uploadDateLabel: uploadDate,
      viewCount: _parseCount(views),
      publishedAt: _parseRelativeDate(uploadDate),
      isLive: tabName == 'streams',
    );
  }

  ChannelVideoItem? _parseFromShortsLockup(Map<String, dynamic> shortsLockup) {
    final videoId =
        shortsLockup['onTap']?['innertubeCommand']?['reelWatchEndpoint']?['videoId']
            as String? ??
        (shortsLockup['entityId'] as String?)?.replaceFirst(
          'shorts-shelf-item-',
          '',
        ) ??
        '';
    if (videoId.isEmpty) return null;

    final title =
        shortsLockup['overlayMetadata']?['primaryText']?['content']
            as String? ??
        '';
    final viewsLabel =
        shortsLockup['overlayMetadata']?['secondaryText']?['content']
            as String? ??
        '';

    final sources =
        shortsLockup['thumbnailViewModel']?['image']?['sources']
            as List<dynamic>?;
    final thumb = sources != null && sources.isNotEmpty
        ? sources.last['url'] as String? ?? ''
        : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

    return ChannelVideoItem(
      videoId: videoId,
      title: title,
      thumbnailUrl: thumb,
      viewCountLabel: viewsLabel,
      viewCount: _parseCount(viewsLabel),
    );
  }

  ChannelVideoItem _parseFromReel(Map<String, dynamic> reel) {
    final videoId = reel['videoId'] as String? ?? '';
    final title =
        reel['headline']?['simpleText'] as String? ??
        (reel['headline']?['runs'] as List<dynamic>?)?.firstOrNull?['text']
            as String? ??
        '';
    final viewsLabel =
        reel['viewCountText']?['simpleText'] as String? ??
        (reel['viewCountText']?['runs'] as List<dynamic>?)?.firstOrNull?['text']
            as String? ??
        '';

    final sources = reel['thumbnail']?['thumbnails'] as List<dynamic>?;
    final thumb = sources != null && sources.isNotEmpty
        ? sources.last['url'] as String? ?? ''
        : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

    return ChannelVideoItem(
      videoId: videoId,
      title: title,
      thumbnailUrl: thumb,
      viewCountLabel: viewsLabel,
      viewCount: _parseCount(viewsLabel),
    );
  }

  /// Approximates an absolute date from YouTube's relative labels like
  /// "2 days ago" / "Streamed 1 year ago". Returns null when unparsable
  /// (e.g. "Scheduled for ..." or localized labels).
  DateTime? _parseRelativeDate(String text) {
    final t = text.toLowerCase().replaceAll('streamed', '').trim();
    final match = RegExp(
      r'(\d+)\s+(second|minute|hour|day|week|month|year)s?\s+ago',
    ).firstMatch(t);
    if (match == null) return null;
    final n = int.tryParse(match.group(1)!);
    if (n == null) return null;

    final now = DateTime.now();
    switch (match.group(2)!) {
      case 'second':
        return now.subtract(Duration(seconds: n));
      case 'minute':
        return now.subtract(Duration(minutes: n));
      case 'hour':
        return now.subtract(Duration(hours: n));
      case 'week':
        return now.subtract(Duration(days: n * 7));
      case 'month':
        return now.subtract(Duration(days: n * 30));
      case 'year':
        return now.subtract(Duration(days: n * 365));
      default:
        return now.subtract(Duration(days: n));
    }
  }

  @override
  Future<ChannelPlaylistPage> getPlaylists(String channelId) async {
    try {
      final res = await _http.get(
        Uri.parse('https://www.youtube.com/channel/$channelId/playlists?hl=en'),
        headers: _headers,
      );

      final data = _extractInitialData(res.body);
      if (data == null) return const ChannelPlaylistPage();

      final contents = _selectedTabGridContents(data);
      if (contents == null) return const ChannelPlaylistPage();

      final page = _parsePlaylistGrid(contents);

      // Some channels mark a different tab (e.g. Home) as selected even on
      // the /playlists URL. Fall back to walking the whole document, which
      // still finds the "Created playlists" shelves.
      if (page.items.isEmpty) {
        return _collectPlaylists(data, <String>{});
      }
      return page;
    } catch (e) {
      debugPrint('[ChannelRepository.getPlaylists] Failed for $channelId: $e');
      return const ChannelPlaylistPage();
    }
  }

  /// Parses a playlists grid (initial page or continuation response) into
  /// items + next-page continuation token.
  ///
  /// Playlists pages nest their items in several ways depending on the
  /// channel (richGrid, itemSection > gridRenderer, shelves with
  /// horizontalListRenderer), so this walks the tree recursively.
  ChannelPlaylistPage _parsePlaylistGrid(List<dynamic> contents) {
    final seen = <String>{};
    final page = _collectPlaylists(contents, seen);
    return page;
  }

  /// Recursively collects playlist items + continuation token from [node].
  ChannelPlaylistPage _collectPlaylists(
    dynamic node,
    Set<String> seen,
  ) {
    final items = <ChannelPlaylistItem>[];
    String? continuation;

    void walk(dynamic n, int depth) {
      if (depth > 14) return;
      if (n is Map<String, dynamic>) {
        final gridPlaylist = n['gridPlaylistRenderer'];
        if (gridPlaylist is Map<String, dynamic>) {
          final pl = _parsePlaylistFromGrid(gridPlaylist);
          if (pl != null && seen.add(pl.playlistId)) items.add(pl);
        }

        final lockup = n['lockupViewModel'];
        if (lockup is Map<String, dynamic>) {
          // Only playlist lockups — the home tab also shelves videos.
          final contentType = lockup['contentType'] as String? ?? '';
          final contentId = lockup['contentId'] as String? ?? '';
          final isPlaylist =
              contentType.contains('PLAYLIST') ||
              contentId.startsWith('PL') ||
              contentId.startsWith('OLAK5uy') ||
              contentId.startsWith('UU');
          if (isPlaylist) {
            final pl = _parsePlaylistFromLockup(lockup);
            if (pl != null && seen.add(pl.playlistId)) items.add(pl);
          }
        }

        final token =
            n['continuationItemRenderer']?['continuationEndpoint']?['continuationCommand']?['token']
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
    return ChannelPlaylistPage(
      items: items,
      continuationToken: continuation,
    );
  }

  ChannelPlaylistItem? _parsePlaylistFromLockup(Map<String, dynamic> lockup) {
    final plId = lockup['contentId'] as String? ?? '';
    final title =
        lockup['metadata']?['lockupMetadataViewModel']?['title']?['content']
            as String? ??
        '';
    final sources =
        lockup['contentImage']?['collectionThumbnailViewModel']?['primaryThumbnail']?['thumbnailViewModel']?['image']?['sources']
            as List<dynamic>? ??
        lockup['contentImage']?['thumbnailViewModel']?['image']?['sources']
            as List<dynamic>?;
    final thumb = sources != null && sources.isNotEmpty
        ? sources.last['url'] as String? ?? ''
        : '';

    String count = '';
    final metaRows =
        lockup['metadata']?['lockupMetadataViewModel']?['metadata']?['contentMetadataViewModel']?['metadataRows']
            as List<dynamic>?;
    if (metaRows != null && metaRows.isNotEmpty) {
      final parts = metaRows.first['metadataParts'] as List<dynamic>?;
      if (parts != null) {
        // Prefer a numeric label ("35 videos") over "View full playlist".
        for (final p in parts) {
          final text = p['text']?['content'] as String? ?? '';
          if (RegExp(r'\d').hasMatch(text)) {
            count = text;
            break;
          }
        }
      }
    }

    if (plId.isEmpty || title.isEmpty) return null;
    return ChannelPlaylistItem(
      playlistId: plId,
      title: title,
      thumbnailUrl: thumb,
      videoCountLabel: count,
    );
  }

  ChannelPlaylistItem? _parsePlaylistFromGrid(
    Map<String, dynamic> gridPlaylist,
  ) {
    final plId = gridPlaylist['playlistId'] as String? ?? '';
    final title =
        gridPlaylist['title']?['runs']?[0]?['text'] as String? ??
        gridPlaylist['title']?['simpleText'] as String? ??
        '';
    final count =
        gridPlaylist['videoCountShortText']?['simpleText'] as String? ??
        gridPlaylist['videoCountText']?['runs']?[0]?['text'] as String? ??
        '';
    final thumbSources =
        gridPlaylist['thumbnail']?['thumbnails'] as List<dynamic>?;
    final thumb = thumbSources != null && thumbSources.isNotEmpty
        ? thumbSources.last['url'] as String? ?? ''
        : '';

    if (plId.isEmpty || title.isEmpty) return null;
    return ChannelPlaylistItem(
      playlistId: plId,
      title: title,
      thumbnailUrl: thumb,
      videoCountLabel: count,
    );
  }

  int? _parseCount(String text) {
    // Strip thousand separators so "932,000" is not misread as "932".
    final normalized = text.replaceAll(',', '');
    final exp = RegExp(r'(\d+(?:\.\d+)?)\s*([KkMmBb])?');
    final match = exp.firstMatch(normalized);
    if (match == null) return null;
    final numVal = double.tryParse(match.group(1) ?? '');
    if (numVal == null) return null;
    final unit = match.group(2)?.toUpperCase();
    if (unit == 'K') return (numVal * 1000).toInt();
    if (unit == 'M') return (numVal * 1000000).toInt();
    if (unit == 'B') return (numVal * 1000000000).toInt();
    return numVal.toInt();
  }
}
