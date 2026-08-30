import 'package:equatable/equatable.dart';
import '../data/models/channel_detail.dart';

enum ChannelDetailStatus { initial, loading, success, failure }

class ChannelDetailState extends Equatable {
  const ChannelDetailState({
    this.status = ChannelDetailStatus.initial,
    this.channelId = '',
    this.detail,
    this.videos = const [],
    this.shorts = const [],
    this.streams = const [],
    this.playlists = const [],
    this.errorMessage,
  });

  final ChannelDetailStatus status;
  final String channelId;
  final ChannelDetail? detail;
  final List<ChannelVideoItem> videos;
  final List<ChannelVideoItem> shorts;
  final List<ChannelVideoItem> streams;
  final List<ChannelPlaylistItem> playlists;
  final String? errorMessage;

  ChannelDetailState copyWith({
    ChannelDetailStatus? status,
    String? channelId,
    ChannelDetail? detail,
    List<ChannelVideoItem>? videos,
    List<ChannelVideoItem>? shorts,
    List<ChannelVideoItem>? streams,
    List<ChannelPlaylistItem>? playlists,
    String? errorMessage,
  }) {
    return ChannelDetailState(
      status: status ?? this.status,
      channelId: channelId ?? this.channelId,
      detail: detail ?? this.detail,
      videos: videos ?? this.videos,
      shorts: shorts ?? this.shorts,
      streams: streams ?? this.streams,
      playlists: playlists ?? this.playlists,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    channelId,
    detail,
    videos,
    shorts,
    streams,
    playlists,
    errorMessage,
  ];
}
