import 'package:equatable/equatable.dart';

sealed class PlaylistEvent extends Equatable {
  const PlaylistEvent();
  @override
  List<Object?> get props => [];
}

class PlaylistRequested extends PlaylistEvent {
  const PlaylistRequested(this.playlistId);
  final String playlistId;
  @override
  List<Object?> get props => [playlistId];
}

class PlaylistRetryRequested extends PlaylistEvent {
  const PlaylistRetryRequested(this.playlistId);
  final String playlistId;
  @override
  List<Object?> get props => [playlistId];
}

/// Load-more for the playlist's video list (infinite scroll).
class PlaylistNextPageRequested extends PlaylistEvent {
  const PlaylistNextPageRequested();
}
