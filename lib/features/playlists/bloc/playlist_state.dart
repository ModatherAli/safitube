import 'package:equatable/equatable.dart';

import '../../../domain/entities/playlist.dart';

enum PlaylistStatus { initial, loading, success, failure }

class PlaylistState extends Equatable {
  const PlaylistState({
    this.status = PlaylistStatus.initial,
    this.playlistId = '',
    this.detail,
    this.videos = const [],
    this.isLoadingMore = false,
    this.continuationToken,
    this.errorMessage,
  });

  final PlaylistStatus status;
  final String playlistId;
  final PlaylistDetail? detail;

  /// Videos accumulated so far (initial page + all loaded continuation pages).
  final List<PlaylistVideoItem> videos;
  final bool isLoadingMore;

  /// Token of the next page of videos (null = exhausted). Owned by the state
  /// so switching playlists can never leak a token across playlists.
  final String? continuationToken;
  final String? errorMessage;

  bool get hasMore => continuationToken != null;

  PlaylistState copyWith({
    PlaylistStatus? status,
    String? playlistId,
    PlaylistDetail? detail,
    bool clearDetail = false,
    List<PlaylistVideoItem>? videos,
    bool? isLoadingMore,
    String? continuationToken,
    bool clearToken = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlaylistState(
      status: status ?? this.status,
      playlistId: playlistId ?? this.playlistId,
      detail: clearDetail ? null : (detail ?? this.detail),
      videos: videos ?? this.videos,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      continuationToken: clearToken
          ? null
          : (continuationToken ?? this.continuationToken),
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
    continuationToken,
    errorMessage,
  ];
}
