import '../entities/channel.dart';

/// Cache keys shared between the repository (writer) and the detail bloc
/// (stale-while-revalidate reader). Part of the repository's caching
/// protocol: the bloc peeks these keys to render cached content instantly
/// while a fresh fetch is in flight.
abstract final class ChannelCacheKeys {
  static String header(String channelId) => 'channel/header/$channelId';
  static String videos(String channelId) => 'channel/tab/$channelId/videos';
  static String shorts(String channelId) => 'channel/tab/$channelId/shorts';
  static String streams(String channelId) => 'channel/tab/$channelId/streams';
  static String playlists(String channelId) => 'channel/playlists/$channelId';
}

abstract class ChannelRepository {
  /// Channel header: metadata, about info, and the tabs it advertises.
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
}
