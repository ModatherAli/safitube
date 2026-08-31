import 'package:equatable/equatable.dart';

class ChannelLinkItem extends Equatable {
  const ChannelLinkItem({required this.title, required this.url});
  final String title;
  final String url;

  @override
  List<Object?> get props => [title, url];
}

/// Sort options shown in the per-tab filter row (mirrors YouTube's chips).
enum ChannelSortOption { latest, popular, oldest }

/// A sort chip exposed by YouTube for a channel tab ("Latest", "Popular", ...)
/// together with its server-side continuation token.
class ChannelSortChip extends Equatable {
  const ChannelSortChip({required this.label, required this.token});
  final String label;
  final String token;

  @override
  List<Object?> get props => [label, token];
}

/// A page of video items fetched from a channel tab, carrying the
/// continuation token for the next page and the available sort chips.
class ChannelVideoPage extends Equatable {
  const ChannelVideoPage({
    this.items = const [],
    this.sortChips = const [],
    this.continuationToken,
  });

  final List<ChannelVideoItem> items;
  final List<ChannelSortChip> sortChips;
  final String? continuationToken;

  bool get hasMore => continuationToken != null;

  @override
  List<Object?> get props => [items, sortChips, continuationToken];
}

/// A page of playlists fetched from the channel's playlists tab.
class ChannelPlaylistPage extends Equatable {
  const ChannelPlaylistPage({this.items = const [], this.continuationToken});

  final List<ChannelPlaylistItem> items;
  final String? continuationToken;

  bool get hasMore => continuationToken != null;

  @override
  List<Object?> get props => [items, continuationToken];
}

class ChannelVideoItem extends Equatable {
  const ChannelVideoItem({
    required this.videoId,
    required this.title,
    required this.thumbnailUrl,
    this.durationLabel = '',
    this.viewCountLabel = '',
    this.uploadDateLabel = '',
    this.viewCount,
    this.publishedAt,
    this.isLive = false,
  });

  final String videoId;
  final String title;
  final String thumbnailUrl;
  final String durationLabel;
  final String viewCountLabel;
  final String uploadDateLabel;

  /// Numeric view count (parsed from [viewCountLabel]) used for the
  /// client-side "Popular" sort fallback.
  final int? viewCount;

  /// Approximate publish date (parsed from [uploadDateLabel]) used for the
  /// client-side "Latest"/"Oldest" sort fallback.
  final DateTime? publishedAt;

  final bool isLive;

  @override
  List<Object?> get props => [
    videoId,
    title,
    thumbnailUrl,
    durationLabel,
    viewCountLabel,
    uploadDateLabel,
    viewCount,
    publishedAt,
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
    this.availableTabs = const [],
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

  /// Content tab names the channel actually advertises on its home page,
  /// e.g. ['videos', 'shorts', 'streams', 'playlists']. Used to decide which
  /// tabs appear on the detail screen even before their first page loads.
  final List<String> availableTabs;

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
    availableTabs,
  ];
}
