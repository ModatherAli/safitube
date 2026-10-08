import 'package:equatable/equatable.dart';

import '../../../domain/entities/channel.dart';
import 'channel_detail_state.dart';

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

/// Load-more for one of the channel's content tabs (infinite scroll).
class ChannelTabNextPageRequested extends ChannelDetailEvent {
  const ChannelTabNextPageRequested(this.tab);
  final ChannelTab tab;
  @override
  List<Object?> get props => [tab];
}

/// Change the sort order of one tab (server-side via YouTube's chips when
/// available, client-side fallback otherwise).
class ChannelTabSortChanged extends ChannelDetailEvent {
  const ChannelTabSortChanged(this.tab, this.sort);
  final ChannelTab tab;
  final ChannelSortOption sort;
  @override
  List<Object?> get props => [tab, sort];
}

class ChannelDetailRefreshRequested extends ChannelDetailEvent {
  const ChannelDetailRefreshRequested(this.channelId);
  final String channelId;
  @override
  List<Object?> get props => [channelId];
}
