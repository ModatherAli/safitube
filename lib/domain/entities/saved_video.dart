import 'package:equatable/equatable.dart';

/// A video saved to Watch Later. Persisted as a JSON map in a Hive box.
class SavedVideo extends Equatable {
  const SavedVideo({
    required this.videoId,
    required this.title,
    required this.channelId,
    required this.author,
    required this.thumbnailUrl,
    this.durationLabel = '',
    required this.savedAt,
  });

  final String videoId;
  final String title;
  final String channelId;
  final String author;
  final String thumbnailUrl;

  /// Pre-formatted duration label (e.g. "12:34"), empty when unknown/live.
  final String durationLabel;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
    'videoId': videoId,
    'title': title,
    'channelId': channelId,
    'author': author,
    'thumbnailUrl': thumbnailUrl,
    'durationLabel': durationLabel,
    'savedAt': savedAt.millisecondsSinceEpoch,
  };

  /// Tolerant: corrupt or partially-written records produce an entry with an
  /// empty videoId, which the repository filters out instead of throwing.
  factory SavedVideo.fromJson(Map<dynamic, dynamic> json) {
    final savedAtRaw = json['savedAt'];
    return SavedVideo(
      videoId: json['videoId'] is String ? json['videoId'] as String : '',
      title: json['title'] is String ? json['title'] as String : '',
      channelId: json['channelId'] is String ? json['channelId'] as String : '',
      author: json['author'] is String ? json['author'] as String : '',
      thumbnailUrl: json['thumbnailUrl'] is String
          ? json['thumbnailUrl'] as String
          : '',
      durationLabel: json['durationLabel'] is String
          ? json['durationLabel'] as String
          : '',
      savedAt: savedAtRaw is int
          ? DateTime.fromMillisecondsSinceEpoch(savedAtRaw)
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  @override
  List<Object?> get props => [
    videoId,
    title,
    channelId,
    author,
    thumbnailUrl,
    durationLabel,
    savedAt,
  ];
}
