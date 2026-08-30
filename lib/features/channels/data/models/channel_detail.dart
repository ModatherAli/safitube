import 'package:equatable/equatable.dart';

class ChannelLinkItem extends Equatable {
  const ChannelLinkItem({required this.title, required this.url});
  final String title;
  final String url;

  @override
  List<Object?> get props => [title, url];
}

class ChannelVideoItem extends Equatable {
  const ChannelVideoItem({
    required this.videoId,
    required this.title,
    required this.thumbnailUrl,
    this.durationLabel = '',
    this.viewCountLabel = '',
    this.uploadDateLabel = '',
    this.isLive = false,
  });

  final String videoId;
  final String title;
  final String thumbnailUrl;
  final String durationLabel;
  final String viewCountLabel;
  final String uploadDateLabel;
  final bool isLive;

  @override
  List<Object?> get props => [
    videoId,
    title,
    thumbnailUrl,
    durationLabel,
    viewCountLabel,
    uploadDateLabel,
    isLive,
  ];
}

class ChannelPlaylistItem extends Equatable {
  const ChannelPlaylistItem({
    required this.playlistId,
    required this.title,
    required this.thumbnailUrl,
    this.videoCountLabel = '',
  });

  final String playlistId;
  final String title;
  final String thumbnailUrl;
  final String videoCountLabel;

  @override
  List<Object?> get props => [playlistId, title, thumbnailUrl, videoCountLabel];
}

class ChannelDetail extends Equatable {
  const ChannelDetail({
    required this.channelId,
    required this.title,
    this.handle = '',
    required this.logoUrl,
    required this.bannerUrl,
    this.subscriberCount,
    this.subscriberCountLabel = '',
    this.videoCountLabel = '',
    this.description = '',
    this.viewCount,
    this.viewCountLabel,
    this.joinDate,
    this.country,
    this.links = const [],
    this.isVerified = false,
  });

  final String channelId;
  final String title;
  final String handle;
  final String logoUrl;
  final String bannerUrl;
  final int? subscriberCount;
  final String subscriberCountLabel;
  final String videoCountLabel;
  final String description;
  final int? viewCount;
  final String? viewCountLabel;
  final String? joinDate;
  final String? country;
  final List<ChannelLinkItem> links;
  final bool isVerified;

  @override
  List<Object?> get props => [
    channelId,
    title,
    handle,
    logoUrl,
    bannerUrl,
    subscriberCount,
    subscriberCountLabel,
    videoCountLabel,
    description,
    viewCount,
    viewCountLabel,
    joinDate,
    country,
    links,
    isVerified,
  ];
}
