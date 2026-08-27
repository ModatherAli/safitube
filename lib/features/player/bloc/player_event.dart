import 'package:equatable/equatable.dart';

sealed class PlayerEvent extends Equatable {
  const PlayerEvent();
  @override
  List<Object?> get props => [];
}

class PlayerRequested extends PlayerEvent {
  const PlayerRequested(this.videoId);
  final String videoId;
  @override
  List<Object?> get props => [videoId];
}

class PlayerRetryRequested extends PlayerEvent {
  const PlayerRetryRequested(this.videoId);
  final String videoId;
  @override
  List<Object?> get props => [videoId];
}
