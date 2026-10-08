import 'package:equatable/equatable.dart';

/// Playback position persisted per video so playback can resume where the
/// user left off. Written at most every few seconds while playing and
/// removed when a video is watched to the end.
class WatchProgress extends Equatable {
  const WatchProgress({
    required this.videoId,
    required this.position,
    this.duration,
    this.title = '',
    this.author = '',
    this.thumbnailUrl = '',
    required this.updatedAt,
  });

  final String videoId;
  final Duration position;
  final Duration? duration;

  /// Denormalized metadata so a "Continue watching" list can be rendered
  /// without re-fetching each video.
  final String title;
  final String author;
  final String thumbnailUrl;
  final DateTime updatedAt;

  /// True when the stored position is worth resuming: past the first
  /// seconds but not effectively at the end.
  bool get isResumable {
    if (position.inSeconds < 10) return false;
    final dur = duration;
    if (dur == null || dur.inSeconds <= 0) return true;
    return position.inSeconds < dur.inSeconds * 0.95;
  }

  Map<String, dynamic> toJson() => {
    'videoId': videoId,
    'positionMs': position.inMilliseconds,
    'durationMs': duration?.inMilliseconds,
    'title': title,
    'author': author,
    'thumbnailUrl': thumbnailUrl,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
  };

  factory WatchProgress.fromJson(Map<dynamic, dynamic> json) {
    final updatedRaw = json['updatedAt'];
    final positionMs = json['positionMs'];
    final durationMs = json['durationMs'];
    return WatchProgress(
      videoId: json['videoId'] is String ? json['videoId'] as String : '',
      position: Duration(
        milliseconds: positionMs is int ? positionMs : 0,
      ),
      duration: durationMs is int ? Duration(milliseconds: durationMs) : null,
      title: json['title'] is String ? json['title'] as String : '',
      author: json['author'] is String ? json['author'] as String : '',
      thumbnailUrl: json['thumbnailUrl'] is String
          ? json['thumbnailUrl'] as String
          : '',
      updatedAt: updatedRaw is int
          ? DateTime.fromMillisecondsSinceEpoch(updatedRaw)
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  @override
  List<Object?> get props => [
    videoId,
    position,
    duration,
    title,
    author,
    thumbnailUrl,
    updatedAt,
  ];
}
