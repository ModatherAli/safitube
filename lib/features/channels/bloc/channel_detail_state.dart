import 'package:equatable/equatable.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../data/models/channel_detail.dart';

enum ChannelDetailStatus { initial, loading, success, failure }

class ChannelDetailState extends Equatable {
  const ChannelDetailState({
    this.status = ChannelDetailStatus.initial,
    this.channelId = '',
    this.detail,
    this.videos = const [],
    this.hasMore = true,
    this.isLoadingMore = false,
    this.errorMessage,
    this.uploadsList,
  });

  final ChannelDetailStatus status;
  final String channelId;
  final ChannelDetail? detail;
  final List<Video> videos;
  final bool hasMore;
  final bool isLoadingMore;
  final String? errorMessage;
  final ChannelUploadsList? uploadsList;

  ChannelDetailState copyWith({
    ChannelDetailStatus? status,
    String? channelId,
    ChannelDetail? detail,
    List<Video>? videos,
    bool? hasMore,
    bool? isLoadingMore,
    String? errorMessage,
    ChannelUploadsList? uploadsList,
  }) {
    return ChannelDetailState(
      status: status ?? this.status,
      channelId: channelId ?? this.channelId,
      detail: detail ?? this.detail,
      videos: videos ?? this.videos,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: errorMessage,
      uploadsList: uploadsList ?? this.uploadsList,
    );
  }

  @override
  List<Object?> get props => [
        status,
        channelId,
        detail,
        videos,
        hasMore,
        isLoadingMore,
        errorMessage,
        uploadsList,
      ];
}
