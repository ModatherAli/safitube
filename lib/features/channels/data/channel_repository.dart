import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../../core/youtube/youtube_client.dart';
import 'models/channel_detail.dart';

abstract class ChannelRepository {
  Future<ChannelDetail> getChannel(String channelId);
  Future<ChannelUploadsList> getUploads(String channelId);
}

class ChannelFailure implements Exception {
  const ChannelFailure(this.message);
  final String message;
  @override
  String toString() => 'ChannelFailure: $message';
}

class YoutubeExplodeChannelRepository implements ChannelRepository {
  YoutubeExplodeChannelRepository({YoutubeExplode? yt})
      : _yt = yt ?? YoutubeClient.instance;

  final YoutubeExplode _yt;

  @override
  Future<ChannelDetail> getChannel(String channelId) async {
    try {
      final channel = await _yt.channels.get(channelId);
      final about = await _yt.channels.getAboutPage(channelId);
      return ChannelDetail(
        channelId: channel.id.value,
        title: channel.title,
        logoUrl: channel.logoUrl,
        bannerUrl: channel.bannerUrl,
        subscriberCount: channel.subscribersCount,
        description: about.description,
        viewCount: about.viewCount,
        joinDate: about.joinDate,
        country: about.country,
        links: about.channelLinks,
        thumbnails: about.thumbnails,
      );
    } catch (e) {
      throw ChannelFailure(e.toString());
    }
  }

  @override
  Future<ChannelUploadsList> getUploads(String channelId) async {
    try {
      // getUploadsFromPage returns first page + handles pagination via nextPage()
      final uploads = await _yt.channels.getUploadsFromPage(channelId);
      return uploads;
    } catch (e) {
      throw ChannelFailure(e.toString());
    }
  }
}
