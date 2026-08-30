import 'package:equatable/equatable.dart';

import '../data/models/playlist_detail.dart';

enum PlaylistStatus { initial, loading, success, failure }

class PlaylistState extends Equatable {
  const PlaylistState({
    this.status = PlaylistStatus.initial,
    this.playlistId = '',
    this.detail,
    this.errorMessage,
  });

  final PlaylistStatus status;
  final String playlistId;
  final PlaylistDetail? detail;
  final String? errorMessage;

  PlaylistState copyWith({
    PlaylistStatus? status,
    String? playlistId,
    PlaylistDetail? detail,
    String? errorMessage,
  }) {
    return PlaylistState(
      status: status ?? this.status,
      playlistId: playlistId ?? this.playlistId,
      detail: detail ?? this.detail,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, playlistId, detail, errorMessage];
}
