import 'package:equatable/equatable.dart';

class PlaylistVideoItem extends Equatable {
  const PlaylistVideoItem({
    required this.videoId,
    required this.title,
    required this.author,
    required this.thumbnailUrl,
    this.durationLabel = '',
    this.viewCountLabel = '',
    this.uploadDateLabel = '',
    this.position = 0,
    this.isLive = false,
  });

  final String videoId;
  final String title;
  final String author;
  final String thumbnailUrl;
  final String durationLabel;
  final String viewCountLabel;
  final String uploadDateLabel;
  final int position;
  final bool isLive;

  @override
  List<Object?> get props => [
    videoId,
    title,
    author,
    thumbnailUrl,
    durationLabel,
    viewCountLabel,
    uploadDateLabel,
    position,
    isLive,
  ];
}

class PlaylistDetail extends Equatable {
  const PlaylistDetail({
    required this.playlistId,
    required this.title,
    this.author = '',
    this.videoCountLabel = '',
    this.thumbnailUrl = '',
    this.description = '',
    this.videos = const [],
    this.continuationToken,
  });

  final String playlistId;
  final String title;
  final String author;
  final String videoCountLabel;
  final String thumbnailUrl;
  final String description;
  final List<PlaylistVideoItem> videos;

  /// Token of the next page of videos (null = no more pages).
  final String? continuationToken;

  bool get hasMore => continuationToken != null;

  PlaylistDetail copyWith({String? continuationToken}) {
    return PlaylistDetail(
      playlistId: playlistId,
      title: title,
      author: author,
      videoCountLabel: videoCountLabel,
      thumbnailUrl: thumbnailUrl,
      description: description,
      videos: videos,
      continuationToken: continuationToken,
    );
  }

  @override
  List<Object?> get props => [
    playlistId,
    title,
    author,
    videoCountLabel,
    thumbnailUrl,
    description,
    videos,
    continuationToken,
  ];
}
