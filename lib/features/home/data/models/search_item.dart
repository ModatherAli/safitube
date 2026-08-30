import 'package:equatable/equatable.dart';

sealed class SearchItem extends Equatable {
  const SearchItem();
}

class VideoSearchItem extends SearchItem {
  const VideoSearchItem({
    required this.videoId,
    required this.title,
    required this.author,
    required this.channelId,
    required this.viewCount,
    required this.durationLabel,
    required this.thumbnailUrl,
    this.uploadDateLabel,
    this.isLive = false,
  });

  final String videoId;
  final String title;
  final String author;
  final String channelId;
  final int viewCount;
  final String durationLabel;
  final String thumbnailUrl;
  final String? uploadDateLabel;
  final bool isLive;

  @override
  List<Object?> get props => [
    videoId,
    title,
    author,
    channelId,
    viewCount,
    durationLabel,
    thumbnailUrl,
    uploadDateLabel,
    isLive,
  ];
}

class ChannelSearchItem extends SearchItem {
  const ChannelSearchItem({
    required this.channelId,
    required this.name,
    required this.description,
    required this.videoCount,
    required this.thumbnailUrl,
  });

  final String channelId;
  final String name;
  final String description;
  final int videoCount;
  final String thumbnailUrl;

  @override
  List<Object?> get props => [
    channelId,
    name,
    description,
    videoCount,
    thumbnailUrl,
  ];
}

class PlaylistSearchItem extends SearchItem {
  const PlaylistSearchItem({
    required this.playlistId,
    required this.title,
    required this.author,
    required this.videoCountLabel,
    required this.thumbnailUrl,
  });

  final String playlistId;
  final String title;
  final String author;
  final String videoCountLabel;
  final String thumbnailUrl;

  @override
  List<Object?> get props => [
    playlistId,
    title,
    author,
    videoCountLabel,
    thumbnailUrl,
  ];
}
