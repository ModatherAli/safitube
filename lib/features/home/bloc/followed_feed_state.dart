import 'package:equatable/equatable.dart';


enum FollowedFeedStatus { initial, loading, loaded, failure }

/// A video from a followed channel, flattened for the feed row.
class FeedVideo extends Equatable {
  const FeedVideo({
    required this.videoId,
    required this.title,
    required this.channelId,
    required this.channelTitle,
    required this.thumbnailUrl,
    this.durationLabel = '',
    this.uploadDateLabel = '',
    this.publishedAt,
  });

  final String videoId;
  final String title;
  final String channelId;
  final String channelTitle;
  final String thumbnailUrl;
  final String durationLabel;
  final String uploadDateLabel;
  final DateTime? publishedAt;

  @override
  List<Object?> get props => [
    videoId,
    title,
    channelId,
    channelTitle,
    thumbnailUrl,
    durationLabel,
    uploadDateLabel,
    publishedAt,
  ];
}

class FollowedFeedState extends Equatable {
  const FollowedFeedState({
    this.status = FollowedFeedStatus.initial,
    this.videos = const [],
    this.errorMessage,
    this.isRefreshing = false,
  });

  final FollowedFeedStatus status;
  final List<FeedVideo> videos;
  final String? errorMessage;

  /// True when a user-initiated refresh is in flight over shown content.
  final bool isRefreshing;

  FollowedFeedState copyWith({
    FollowedFeedStatus? status,
    List<FeedVideo>? videos,
    String? errorMessage,
    bool clearError = false,
    bool? isRefreshing,
  }) {
    return FollowedFeedState(
      status: status ?? this.status,
      videos: videos ?? this.videos,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isRefreshing: isRefreshing ?? this.isRefreshing,
    );
  }

  @override
  List<Object?> get props => [status, videos, errorMessage, isRefreshing];
}
