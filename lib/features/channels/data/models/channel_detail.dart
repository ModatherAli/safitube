import 'package:equatable/equatable.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class ChannelDetail extends Equatable {
  const ChannelDetail({
    required this.channelId,
    required this.title,
    required this.logoUrl,
    required this.bannerUrl,
    required this.subscriberCount,
    this.description,
    this.viewCount,
    this.joinDate,
    this.country,
    this.links = const [],
    this.thumbnails = const [],
  });

  final String channelId;
  final String title;
  final String logoUrl;
  final String bannerUrl;
  final int? subscriberCount;
  final String? description;
  final int? viewCount;
  final String? joinDate;
  final String? country;
  final List<ChannelLink> links;
  final List<Thumbnail> thumbnails;

  @override
  List<Object?> get props => [
        channelId,
        title,
        logoUrl,
        bannerUrl,
        subscriberCount,
        description,
        viewCount,
        joinDate,
        country,
        links,
        thumbnails,
      ];
}
