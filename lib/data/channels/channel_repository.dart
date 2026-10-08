import 'dart:convert';

import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/errors/app_failure.dart';
import '../../core/youtube/youtube_client.dart';
import '../../core/network/response_cache.dart';
import '../../core/network/youtube_http.dart';
import '../../domain/entities/channel.dart';
import '../../domain/repositories/channel_repository.dart';
import 'channel_parser.dart';

/// YouTube channel data via raw channel pages + InnerTube continuations,
/// delegating all payload parsing to [ChannelParser].
///
/// Channel headers and first tab pages are cached in memory (they are large
/// HTML documents that were re-fetched on every visit); continuation and
/// sort-chip pages are never cached.
class InnertubeChannelRepository implements ChannelRepository {
  InnertubeChannelRepository({
    YoutubeHttp? http,
    ResponseCache? cache,
    YoutubeExplode? yt,
  }) : _http = http ?? YoutubeHttp(),
       _cache = cache ?? ResponseCache(),
       _yt = yt ?? YoutubeClient.instance;

  final YoutubeHttp _http;
  final ResponseCache _cache;
  final YoutubeExplode _yt;

  static const _headerTtl = Duration(minutes: 15);
  static const _tabTtl = Duration(minutes: 10);

  @override
  Future<ChannelDetail> getChannel(String channelId) async {
    final cacheKey = 'channel/header/$channelId';
    final cached = _cache.get<ChannelDetail>(cacheKey);
    if (cached != null) return cached;

    try {
      final res = await _http.get(
        Uri.parse('https://www.youtube.com/channel/$channelId?hl=en'),
        headers: Innertube.browserHeaders(),
      );

      final data = ChannelParser.extractInitialData(res.body);
      if (data != null) {
        final detail = ChannelParser.parseChannelHeader(data, channelId);
        if (detail != null) {
          _cache.set(cacheKey, detail, ttl: _headerTtl);
          return detail;
        }
      }

      // Fallback: youtube_explode standard channel get (older layouts).
      final channel = await _yt.channels.get(channelId).timeout(
        const Duration(seconds: 20),
      );
      final detail = ChannelDetail(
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
      _cache.set(cacheKey, detail, ttl: _headerTtl);
      return detail;
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      YoutubeHttp.log('ChannelRepository', 'getChannel($channelId): $e');
      throw AppFailure.from(e, cause: st);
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
      final contents = ChannelParser.continuationResponseContents(data);
      if (contents == null) return const ChannelVideoPage();
      return ChannelParser.parseVideoGrid(contents, 'videos');
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      YoutubeHttp.log('ChannelRepository', 'fetchVideoPage: $e');
      throw AppFailure.from(e, cause: st);
    }
  }

  @override
  Future<ChannelPlaylistPage> fetchPlaylistPage({
    required String token,
  }) async {
    try {
      final data = await _browseWithContinuation(token);
      final contents = ChannelParser.continuationResponseContents(data);
      if (contents == null) return const ChannelPlaylistPage();
      return ChannelParser.parsePlaylistGrid(contents);
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      YoutubeHttp.log('ChannelRepository', 'fetchPlaylistPage: $e');
      throw AppFailure.from(e, cause: st);
    }
  }

  @override
  Future<ChannelPlaylistPage> getPlaylists(String channelId) async {
    final cacheKey = 'channel/playlists/$channelId';
    final cached = _cache.get<ChannelPlaylistPage>(cacheKey);
    if (cached != null) return cached;

    try {
      final res = await _http.get(
        Uri.parse('https://www.youtube.com/channel/$channelId/playlists?hl=en'),
        headers: Innertube.browserHeaders(),
      );

      final data = ChannelParser.extractInitialData(res.body);
      if (data == null) {
        // A 200 page we cannot parse is a layout change or a bot check —
        // surface it instead of silently showing an empty tab.
        throw const AppFailure(
          FailureKind.upstream,
          AppFailure.upstreamMessage,
        );
      }

      final contents = ChannelParser.selectedTabGridContents(data);
      if (contents == null) return const ChannelPlaylistPage();

      final page = ChannelParser.parsePlaylistGrid(contents);

      // Some channels mark a different tab (e.g. Home) as selected even on
      // the /playlists URL. Fall back to walking the whole document, which
      // still finds the "Created playlists" shelves.
      final result = page.items.isEmpty
          ? ChannelParser.collectPlaylists(data, <String>{})
          : page;
      _cache.set(cacheKey, result, ttl: _tabTtl);
      return result;
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      YoutubeHttp.log('ChannelRepository', 'getPlaylists($channelId): $e');
      throw AppFailure.from(e, cause: st);
    }
  }

  Future<ChannelVideoPage> _fetchVideoList(
    String channelId,
    String tabName,
  ) async {
    final cacheKey = 'channel/tab/$channelId/$tabName';
    final cached = _cache.get<ChannelVideoPage>(cacheKey);
    if (cached != null) return cached;

    try {
      final res = await _http.get(
        Uri.parse('https://www.youtube.com/channel/$channelId/$tabName?hl=en'),
        headers: Innertube.browserHeaders(),
      );

      final data = ChannelParser.extractInitialData(res.body);
      if (data == null) {
        throw const AppFailure(
          FailureKind.upstream,
          AppFailure.upstreamMessage,
        );
      }

      final contents = ChannelParser.selectedTabGridContents(data);
      if (contents == null) return const ChannelVideoPage();

      final page = ChannelParser.parseVideoGrid(contents, tabName);
      _cache.set(cacheKey, page, ttl: _tabTtl);
      return page;
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      YoutubeHttp.log(
        'ChannelRepository',
        '_fetchVideoList($channelId/$tabName): $e',
      );
      throw AppFailure.from(e, cause: st);
    }
  }

  /// POSTs to the InnerTube browse endpoint with a continuation (or
  /// sort-chip) token. Never cached — continuations are one-shot.
  Future<Map<String, dynamic>> _browseWithContinuation(String token) async {
    final body = await _http.postJson(
      Uri.parse(
        'https://www.youtube.com/youtubei/v1/browse?key=${Innertube.webApiKey}&continuation=${Uri.encodeComponent(token)}',
      ),
      headers: {
        ...Innertube.browserHeaders(),
        'Content-Type': 'application/json',
      },
      body: jsonEncode(Innertube.webContext()),
    );
    return (body as Map).cast<String, dynamic>();
  }
}
