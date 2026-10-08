import '../../core/network/innertube_json.dart';
import '../../core/network/yt_initial_data.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/thumbnails.dart';
import '../../domain/entities/channel.dart';

/// Pure InnerTube → [ChannelDetail] parsing, split out of the repository so
/// it can be unit-tested against canned payloads without any HTTP.
///
/// Supports both the modern lockup/grid layouts and the legacy renderers.
abstract final class ChannelParser {
  // -------------------------------------------------------------------------
  // Channel header
  // -------------------------------------------------------------------------

  /// Parses `ytInitialData` of a channel page into a [ChannelDetail], or
  /// returns null when the modern page-header layout is absent (the caller
  /// falls back to youtube_explode's standard channel fetch).
  static ChannelDetail? parseChannelHeader(
    Map<String, dynamic> data,
    String channelId,
  ) {
    final phvm = innertubeGet(
      data,
      'header/pageHeaderRenderer/content/pageHeaderViewModel',
    );
    if (phvm is! Map<String, dynamic>) return null;

    final title =
        innertubeGet(phvm, 'title/dynamicTextViewModel/text/content')
            as String? ??
        '';

    // High-res banner + logo (last source = largest variant).
    final bannerSources =
        innertubeGet(
              phvm,
              'banner/imageBannerViewModel/image/sources',
            )
            as List<dynamic>?;
    final bannerUrl = bannerSources != null && bannerSources.isNotEmpty
        ? bannerSources.last['url'] as String? ?? ''
        : '';

    final avatarSources =
        innertubeGet(
              phvm,
              'image/decoratedAvatarViewModel/avatar/avatarViewModel/image/sources',
            )
            as List<dynamic>?;
    final logoUrl = avatarSources != null && avatarSources.isNotEmpty
        ? avatarSources.last['url'] as String? ?? ''
        : '';

    // Metadata rows: handle, subscriber count, video count.
    String handle = '';
    String subscriberCountLabel = '';
    String videoCountLabel = '';
    int? subscriberCount;

    final metadataRows =
        innertubeGet(
              phvm,
              'metadata/contentMetadataViewModel/metadataRows',
            )
            as List<dynamic>?;
    if (metadataRows != null) {
      for (final row in metadataRows) {
        final parts = row['metadataParts'] as List<dynamic>?;
        if (parts == null) continue;
        for (final part in parts) {
          final text = part['text']?['content'] as String? ?? '';
          if (text.startsWith('@')) {
            handle = text;
          } else if (text.toLowerCase().contains('subscriber')) {
            subscriberCountLabel = text;
            subscriberCount = parseCompactCount(text);
          } else if (text.toLowerCase().contains('video')) {
            videoCountLabel = text;
          }
        }
      }
    }

    final description =
        innertubeGet(
              phvm,
              'description/descriptionPreviewViewModel/description/content',
            )
            as String? ??
        '';

    // External links.
    final links = <ChannelLinkItem>[];
    final linkList =
        innertubeGet(phvm, 'links/contentMetadataViewModel/metadataRows')
            as List<dynamic>?;
    if (linkList != null) {
      for (final row in linkList) {
        final parts = row['metadataParts'] as List<dynamic>?;
        if (parts == null) continue;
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
      availableTabs: extractAvailableTabs(data),
    );
  }

  /// Maps tab titles from the channel home page to internal tab keys.
  static List<String> extractAvailableTabs(Map<String, dynamic> data) {
    final tabs = innertubeGet(
      data,
      'contents/twoColumnBrowseResultsRenderer/tabs',
    ) as List<dynamic>?;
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

  // -------------------------------------------------------------------------
  // Tab grids
  // -------------------------------------------------------------------------

  /// Contents list of the selected tab's grid in ytInitialData.
  static List<dynamic>? selectedTabGridContents(Map<String, dynamic> data) {
    final tabs = innertubeGet(
      data,
      'contents/twoColumnBrowseResultsRenderer/tabs',
    ) as List<dynamic>?;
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
  static List<dynamic>? continuationResponseContents(
    Map<String, dynamic> data,
  ) {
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

  /// Parses a video grid (initial tab page or continuation response) into
  /// items + sort chips + next-page continuation token.
  static ChannelVideoPage parseVideoGrid(
    List<dynamic> contents,
    String tabName,
  ) {
    final items = <ChannelVideoItem>[];
    for (final item in contents) {
      if (item is Map<String, dynamic>) {
        final video = parseVideoItem(item, tabName);
        if (video != null) items.add(video);
      }
    }
    return ChannelVideoPage(
      items: items,
      sortChips: parseSortChips(contents),
      continuationToken: findContinuationToken(contents),
    );
  }

  /// Parses the "Latest / Popular / Oldest" filter chip bar if present.
  static List<ChannelSortChip> parseSortChips(List<dynamic> contents) {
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
        final label = innertubeSimpleText(renderer['text']) ?? '';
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

  // -------------------------------------------------------------------------
  // Video items (all renderer shapes seen across Videos / Shorts / Live)
  // -------------------------------------------------------------------------

  static ChannelVideoItem? parseVideoItem(
    Map<String, dynamic> item,
    String tabName,
  ) {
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

  static ChannelVideoItem _parseFromLockup(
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
        innertubeGet(
              lockup,
              'metadata/lockupMetadataViewModel/title/content',
            )
            as String? ??
        lockup['metadata']?['primaryText']?['content'] as String? ??
        '';

    final sources =
        innertubeGet(
              lockup,
              'contentImage/thumbnailViewModel/image/sources',
            )
            as List<dynamic>?;
    final thumb = sources != null && sources.isNotEmpty
        ? sources.last['url'] as String? ?? ''
        : videoThumbnail(videoId);

    // Duration / overlay.
    String duration = '';
    final overlays =
        innertubeGet(lockup, 'contentImage/thumbnailViewModel/overlays')
            as List<dynamic>?;
    if (overlays != null) {
      for (final o in overlays) {
        final text =
            innertubeGet(
                  o,
                  'thumbnailOverlayTimeStatusRenderer/text/content',
                )
                as String? ??
            innertubeGet(
                  o,
                  'thumbnailOverlayTimeStatusRenderer/text/simpleText',
                )
                as String? ??
            '';
        if (text.isNotEmpty) {
          duration = text;
          break;
        }
      }
    }

    // Metadata row (views & upload date).
    String views = '';
    String uploadDate = '';
    final metaRows =
        innertubeGet(
              lockup,
              'metadata/lockupMetadataViewModel/metadata/contentMetadataViewModel/metadataRows',
            )
            as List<dynamic>?;
    if (metaRows != null) {
      for (final row in metaRows) {
        final parts = row['metadataParts'] as List<dynamic>?;
        if (parts == null) continue;
        for (final part in parts) {
          final t = part['text']?['content'] as String? ?? '';
          if (t.toLowerCase().contains('view')) {
            views = t;
          } else if (t.toLowerCase().contains('ago') ||
              t.toLowerCase().contains('streamed')) {
            uploadDate = t;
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
      viewCount: parseCompactCount(views),
      publishedAt: parseRelativeDate(uploadDate),
      isLive: tabName == 'streams' && duration.toLowerCase().contains('live'),
    );
  }

  static ChannelVideoItem _parseFromVideoRenderer(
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
      thumbnailUrl: videoThumbnail(videoId),
      durationLabel: duration,
      viewCountLabel: views,
      uploadDateLabel: uploadDate,
      viewCount: parseCompactCount(views),
      publishedAt: parseRelativeDate(uploadDate),
      isLive: tabName == 'streams',
    );
  }

  static ChannelVideoItem? _parseFromShortsLockup(
    Map<String, dynamic> shortsLockup,
  ) {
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
        : videoThumbnail(videoId);

    return ChannelVideoItem(
      videoId: videoId,
      title: title,
      thumbnailUrl: thumb,
      viewCountLabel: viewsLabel,
      viewCount: parseCompactCount(viewsLabel),
    );
  }

  static ChannelVideoItem _parseFromReel(Map<String, dynamic> reel) {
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
        : videoThumbnail(videoId);

    return ChannelVideoItem(
      videoId: videoId,
      title: title,
      thumbnailUrl: thumb,
      viewCountLabel: viewsLabel,
      viewCount: parseCompactCount(viewsLabel),
    );
  }

  /// Approximates an absolute date from YouTube's relative labels like
  /// "2 days ago" / "Streamed 1 year ago". Returns null when unparsable
  /// (e.g. "Scheduled for ..." or localized labels).
  static DateTime? parseRelativeDate(String text) {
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

  // -------------------------------------------------------------------------
  // Playlists tab
  // -------------------------------------------------------------------------

  /// Parses a playlists grid (initial page or continuation response) into
  /// items + next-page continuation token. Playlist pages nest their items
  /// in several ways depending on the channel (richGrid, itemSection >
  /// gridRenderer, shelves with horizontalListRenderer), so this walks the
  /// tree recursively.
  static ChannelPlaylistPage parsePlaylistGrid(List<dynamic> contents) {
    return collectPlaylists(contents, <String>{});
  }

  /// Recursively collects playlist items + continuation token from [node].
  static ChannelPlaylistPage collectPlaylists(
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

  static ChannelPlaylistItem? _parsePlaylistFromLockup(
    Map<String, dynamic> lockup,
  ) {
    final plId = lockup['contentId'] as String? ?? '';
    final title =
        innertubeGet(
              lockup,
              'metadata/lockupMetadataViewModel/title/content',
            )
            as String? ??
        '';
    final sources =
        innertubeGet(
              lockup,
              'contentImage/collectionThumbnailViewModel/primaryThumbnail/thumbnailViewModel/image/sources',
            )
            as List<dynamic>? ??
        innertubeGet(lockup, 'contentImage/thumbnailViewModel/image/sources')
            as List<dynamic>?;
    final thumb = sources != null && sources.isNotEmpty
        ? sources.last['url'] as String? ?? ''
        : '';

    String count = '';
    final metaRows =
        innertubeGet(
              lockup,
              'metadata/lockupMetadataViewModel/metadata/contentMetadataViewModel/metadataRows',
            )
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

  static ChannelPlaylistItem? _parsePlaylistFromGrid(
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
    final thumbSources = gridPlaylist['thumbnail']?['thumbnails']
        as List<dynamic>?;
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

  /// Re-exports the ytInitialData extractor for repository use.
  static Map<String, dynamic>? extractInitialData(String html) =>
      extractYtInitialData(html);
}
