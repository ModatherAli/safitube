import 'package:equatable/equatable.dart';

class VideoDetail extends Equatable {
  const VideoDetail({
    required this.videoId,
    required this.title,
    required this.author,
    required this.channelId,
    required this.channelTitle,
    required this.description,
    required this.viewCount,
    required this.likeCount,
    required this.publishDate,
    required this.uploadDate,
    required this.duration,
    required this.thumbnailUrl,
    required this.isLive,
    this.keywords = const [],
  });

  final String videoId;
  final String title;
  final String author;
  final String channelId;
  final String channelTitle;
  final String description;
  final int viewCount;
  final int? likeCount;
  final DateTime? publishDate;
  final DateTime? uploadDate;
  final Duration? duration;
  final String thumbnailUrl;
  final bool isLive;
  final List<String> keywords;

  @override
  List<Object?> get props => [
        videoId,
        title,
        author,
        channelId,
        channelTitle,
        description,
        viewCount,
        likeCount,
        publishDate,
        uploadDate,
        duration,
        thumbnailUrl,
        isLive,
        keywords,
      ];
}
