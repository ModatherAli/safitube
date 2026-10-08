import 'package:equatable/equatable.dart';

import '../../../domain/entities/saved_channel.dart';

sealed class SavedChannelsEvent extends Equatable {
  const SavedChannelsEvent();
  @override
  List<Object?> get props => [];
}

class SavedChannelsLoadRequested extends SavedChannelsEvent {
  const SavedChannelsLoadRequested();
}

class SaveChannelRequested extends SavedChannelsEvent {
  const SaveChannelRequested(this.channel);
  final SavedChannel channel;
  @override
  List<Object?> get props => [channel];
}

class RemoveChannelRequested extends SavedChannelsEvent {
  const RemoveChannelRequested(this.channelId);
  final String channelId;
  @override
  List<Object?> get props => [channelId];
}
