import 'package:equatable/equatable.dart';

import '../data/models/playlist_detail.dart';

enum PlaylistStatus { initial, loading, success, failure }

class PlaylistState extends Equatable {
  const PlaylistState({
    this.status = PlaylistStatus.initial,
    this.playlistId = '',
    this.detail,
    this.videos = const [],
    this.isLoadingMore = false,
    this.errorMessage,
  });

  final PlaylistStatus status;
  final String playlistId;
  final PlaylistDetail? detail;

  /// Videos accumulated so far (initial page + all loaded continuation pages).
  final List<PlaylistVideoItem> videos;
  final bool isLoadingMore;
  final String? errorMessage;

  bool get hasMore => detail?.hasMore ?? false;

  PlaylistState copyWith({
    PlaylistStatus? status,
    String? playlistId,
    PlaylistDetail? detail,
    List<PlaylistVideoItem>? videos,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlaylistState(
      status: status ?? this.status,
      playlistId: playlistId ?? this.playlistId,
      detail: detail ?? this.detail,
      videos: videos ?? this.videos,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    status,
    playlistId,
    detail,
    videos,
    isLoadingMore,
    errorMessage,
  ];
}
