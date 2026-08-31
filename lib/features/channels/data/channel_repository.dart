import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../../core/youtube/youtube_client.dart';
import 'models/channel_detail.dart';

abstract class ChannelRepository {
  Future<ChannelDetail> getChannel(String channelId);
  Future<List<ChannelVideoItem>> getVideos(String channelId);
  Future<List<ChannelVideoItem>> getShorts(String channelId);
  Future<List<ChannelVideoItem>> getStreams(String channelId);
  Future<List<ChannelPlaylistItem>> getPlaylists(String channelId);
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
      final res = await _http.get(
        Uri.parse('https://www.youtube.com/channel/$channelId?hl=en'),
        headers: _headers,
      );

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
      );
    } catch (e) {
      debugPrint('[ChannelRepository.getChannel] Failed for $channelId: $e');
      throw ChannelFailure(e.toString());
    }
  }

  @override
  Future<List<ChannelVideoItem>> getVideos(String channelId) async {
    return _fetchVideoList(channelId, 'videos');
  }

  @override
  Future<List<ChannelVideoItem>> getShorts(String channelId) async {
    return _fetchVideoList(channelId, 'shorts');
  }

  @override
  Future<List<ChannelVideoItem>> getStreams(String channelId) async {
    return _fetchVideoList(channelId, 'streams');
  }

  Future<List<ChannelVideoItem>> _fetchVideoList(
    String channelId,
    String tabName,
  ) async {
    try {
      final res = await _http.get(
        Uri.parse('https://www.youtube.com/channel/$channelId/$tabName?hl=en'),
        headers: _headers,
      );

      final data = _extractInitialData(res.body);
      if (data == null) return const [];

      final tabs =
          data['contents']?['twoColumnBrowseResultsRenderer']?['tabs']
              as List<dynamic>?;
      if (tabs == null) return const [];

      final selectedTab = tabs.firstWhere(
        (t) => t['tabRenderer']?['selected'] == true,
        orElse: () => null,
      );
      if (selectedTab == null) return const [];

      final richGrid =
          selectedTab['tabRenderer']?['content']?['richGridRenderer']?['contents']
              as List<dynamic>? ??
          selectedTab['tabRenderer']?['content']?['sectionListRenderer']?['contents']
              as List<dynamic>?;
      if (richGrid == null) return const [];

      final items = <ChannelVideoItem>[];
      for (final item in richGrid) {
        final lockup =
            item['richItemRenderer']?['content']?['lockupViewModel']
                as Map<String, dynamic>?;
        final videoRenderer =
            item['richItemRenderer']?['content']?['videoRenderer']
                as Map<String, dynamic>?;
        final gridVideo = item['gridVideoRenderer'] as Map<String, dynamic>?;

        if (lockup != null) {
          final videoId =
              lockup['contentId'] as String? ??
              lockup['rendererContext']?['commandContext']?['onTap']?['innertubeCommand']?['watchEndpoint']?['videoId']
                  as String? ??
              lockup['rendererContext']?['commandContext']?['onTap']?['innertubeCommand']?['reelWatchEndpoint']?['videoId']
                  as String? ??
              '';
          if (videoId.isEmpty) continue;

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
                      t.toLowerCase().contains('stream') ||
                      t.toLowerCase().contains('scheduled')) {
                    uploadDate = t;
                  }
                }
              }
            }
          }

          items.add(
            ChannelVideoItem(
              videoId: videoId,
              title: title,
              thumbnailUrl: thumb,
              durationLabel: duration,
              viewCountLabel: views,
              uploadDateLabel: uploadDate,
              isLive:
                  tabName == 'streams' &&
                  duration.toLowerCase().contains('live'),
            ),
          );
        } else if (videoRenderer != null || gridVideo != null) {
          final vr = videoRenderer ?? gridVideo!;
          final videoId = vr['videoId'] as String? ?? '';
          if (videoId.isEmpty) continue;

          final title =
              vr['title']?['runs']?[0]?['text'] as String? ??
              vr['title']?['simpleText'] as String? ??
              '';
          final duration =
              vr['thumbnailOverlays']?[0]?['thumbnailOverlayTimeStatusRenderer']?['text']?['simpleText']
                  as String? ??
              '';
          final views = vr['viewCountText']?['simpleText'] as String? ?? '';
          final uploadDate =
              vr['publishedTimeText']?['simpleText'] as String? ?? '';

          items.add(
            ChannelVideoItem(
              videoId: videoId,
              title: title,
              thumbnailUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
              durationLabel: duration,
              viewCountLabel: views,
              uploadDateLabel: uploadDate,
              isLive: tabName == 'streams',
            ),
          );
        }
      }

      return items;
    } catch (e) {
      debugPrint(
        '[ChannelRepository._fetchVideoList] Failed for $channelId/$tabName: $e',
      );
      return const [];
    }
  }

  @override
  Future<List<ChannelPlaylistItem>> getPlaylists(String channelId) async {
    try {
      final res = await _http.get(
        Uri.parse('https://www.youtube.com/channel/$channelId/playlists?hl=en'),
        headers: _headers,
      );

      final data = _extractInitialData(res.body);
      if (data == null) return const [];

      final tabs =
          data['contents']?['twoColumnBrowseResultsRenderer']?['tabs']
              as List<dynamic>?;
      if (tabs == null) return const [];

      final selectedTab = tabs.firstWhere(
        (t) => t['tabRenderer']?['selected'] == true,
        orElse: () => null,
      );
      if (selectedTab == null) return const [];

      final grid =
          selectedTab['tabRenderer']?['content']?['richGridRenderer']?['contents']
              as List<dynamic>? ??
          selectedTab['tabRenderer']?['content']?['sectionListRenderer']?['contents']
              as List<dynamic>?;
      if (grid == null) return const [];

      final playlists = <ChannelPlaylistItem>[];
      for (final item in grid) {
        final lockup =
            item['richItemRenderer']?['content']?['lockupViewModel']
                as Map<String, dynamic>?;
        final gridPlaylist =
            item['gridPlaylistRenderer'] as Map<String, dynamic>?;

        if (lockup != null) {
          final plId = lockup['contentId'] as String? ?? '';
          final title =
              lockup['metadata']?['lockupMetadataViewModel']?['title']?['content']
                  as String? ??
              '';
          final sources =
              lockup['contentImage']?['collectionThumbnailViewModel']?['primaryThumbnail']?['thumbnailViewModel']?['image']?['sources']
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
            if (parts != null && parts.isNotEmpty) {
              count = parts.first['text']?['content'] as String? ?? '';
            }
          }

          if (plId.isNotEmpty && title.isNotEmpty) {
            playlists.add(
              ChannelPlaylistItem(
                playlistId: plId,
                title: title,
                thumbnailUrl: thumb,
                videoCountLabel: count,
              ),
            );
          }
        } else if (gridPlaylist != null) {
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

          if (plId.isNotEmpty && title.isNotEmpty) {
            playlists.add(
              ChannelPlaylistItem(
                playlistId: plId,
                title: title,
                thumbnailUrl: thumb,
                videoCountLabel: count,
              ),
            );
          }
        }
      }

      return playlists;
    } catch (e) {
      debugPrint('[ChannelRepository.getPlaylists] Failed for $channelId: $e');
      return const [];
    }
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
