import 'package:equatable/equatable.dart';

import '../../../../domain/entities/saved_video.dart';

sealed class WatchLaterEvent extends Equatable {
  const WatchLaterEvent();
  @override
  List<Object?> get props => [];
}

class WatchLaterLoadRequested extends WatchLaterEvent {
  const WatchLaterLoadRequested();
}

/// Adds the video, or removes it when already present (toggle semantics).
class WatchLaterToggled extends WatchLaterEvent {
  const WatchLaterToggled(this.video);
  final SavedVideo video;
  @override
  List<Object?> get props => [video];
}

class WatchLaterRemoveRequested extends WatchLaterEvent {
  const WatchLaterRemoveRequested(this.videoId);
  final String videoId;
  @override
  List<Object?> get props => [videoId];
}
