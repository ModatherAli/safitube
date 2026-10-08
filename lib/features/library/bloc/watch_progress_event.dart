import 'package:equatable/equatable.dart';

sealed class WatchProgressEvent extends Equatable {
  const WatchProgressEvent();
  @override
  List<Object?> get props => [];
}

class WatchProgressLoadRequested extends WatchProgressEvent {
  const WatchProgressLoadRequested();
}

class WatchProgressRemoveRequested extends WatchProgressEvent {
  const WatchProgressRemoveRequested(this.videoId);
  final String videoId;
  @override
  List<Object?> get props => [videoId];
}
