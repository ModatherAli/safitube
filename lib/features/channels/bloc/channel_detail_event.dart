import 'package:equatable/equatable.dart';

sealed class ChannelDetailEvent extends Equatable {
  const ChannelDetailEvent();
  @override
  List<Object?> get props => [];
}

class ChannelDetailRequested extends ChannelDetailEvent {
  const ChannelDetailRequested(this.channelId);
  final String channelId;
  @override
  List<Object?> get props => [channelId];
}

class ChannelUploadsNextPageRequested extends ChannelDetailEvent {
  const ChannelUploadsNextPageRequested();
}

class ChannelDetailRefreshRequested extends ChannelDetailEvent {
  const ChannelDetailRefreshRequested(this.channelId);
  final String channelId;
  @override
  List<Object?> get props => [channelId];
}
