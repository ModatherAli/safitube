import 'package:equatable/equatable.dart';

import '../../../../domain/entities/saved_video.dart';

enum WatchLaterStatus { initial, loading, loaded, failure }

class WatchLaterState extends Equatable {
  const WatchLaterState({
    this.status = WatchLaterStatus.initial,
    this.videos = const [],
    this.errorMessage,
  });

  final WatchLaterStatus status;
  final List<SavedVideo> videos;
  final String? errorMessage;

  bool isSaved(String videoId) =>
      videos.any((v) => v.videoId == videoId);

  WatchLaterState copyWith({
    WatchLaterStatus? status,
    List<SavedVideo>? videos,
    String? errorMessage,
    bool clearError = false,
  }) {
    return WatchLaterState(
      status: status ?? this.status,
      videos: videos ?? this.videos,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, videos, errorMessage];
}
