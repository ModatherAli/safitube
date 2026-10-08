import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../entities/video.dart';

abstract class VideoRepository {
  /// Metadata + available download formats. Throws [AppFailure]-mapped
  /// failures — never returns placeholder data.
  Future<VideoDetail> getVideo(String videoId);

  /// Best playable URL (HLS for live streams, otherwise highest-bitrate
  /// muxed stream).
  Future<String> getWatchUrl(String videoId);

  Future<List<Video>> getRelatedVideos(String videoId);

  /// Channel logo/banner for a video's channel — used when subscribing from
  /// the player, where only the channel id is known.
  Future<({String logoUrl, String bannerUrl})> getChannelArt(String channelId);
}
