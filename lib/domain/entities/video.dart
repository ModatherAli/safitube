import 'package:equatable/equatable.dart';

/// A downloadable media format for a video (muxed, video-only or audio-only).
class DownloadFormat extends Equatable {
  const DownloadFormat({
    required this.itag,
    required this.mimeType,
    required this.qualityLabel,
    required this.fileExtension,
    required this.isAudioOnly,
    required this.hasAudio,
    required this.url,
    this.width,
    this.height,
    this.framerate,
    this.bitrate = 0,
    this.sizeBytes = 0,
  });

  final int itag;
  final String mimeType;

  /// Human label, e.g. "1080p", "360p60", "128kbps".
  final String qualityLabel;

  /// File extension without dot, e.g. "mp4", "webm", "m4a".
  final String fileExtension;
  final bool isAudioOnly;
  final bool hasAudio;
  final String url;
  final int? width;
  final int? height;
  final int? framerate;
  final int bitrate;
  final int sizeBytes;

  bool get isVideo => !isAudioOnly;

  /// e.g. "1920x1080" or "" for audio.
  String get resolutionLabel {
    if (width == null || height == null) return '';
    return '${width}x$height';
  }

  @override
  List<Object?> get props => [
    itag,
    mimeType,
    qualityLabel,
    fileExtension,
    isAudioOnly,
    hasAudio,
    url,
    width,
    height,
    framerate,
    bitrate,
    sizeBytes,
  ];
}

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
    this.availableFormats = const [],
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

  /// Streams available for download and quality switching, from the video
  /// manifest. Empty when the manifest could not be fetched.
  final List<DownloadFormat> availableFormats;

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
    availableFormats,
  ];
}
