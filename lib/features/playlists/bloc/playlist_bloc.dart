import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/playlist_detail.dart';
import '../data/playlist_repository.dart';
import 'playlist_event.dart';
import 'playlist_state.dart';

class PlaylistBloc extends Bloc<PlaylistEvent, PlaylistState> {
  PlaylistBloc({required this.repository}) : super(const PlaylistState()) {
    on<PlaylistRequested>(_onRequested);
    on<PlaylistRetryRequested>(_onRetry);
    on<PlaylistNextPageRequested>(_onNextPage);
  }

  final PlaylistRepository repository;

  Future<void> _onRequested(
    PlaylistRequested event,
    Emitter<PlaylistState> emit,
  ) async {
    emit(
      state.copyWith(
        status: PlaylistStatus.loading,
        playlistId: event.playlistId,
        errorMessage: null,
      ),
    );

    try {
      final detail = await repository.getPlaylist(event.playlistId);
      emit(
        state.copyWith(
          status: PlaylistStatus.success,
          detail: detail,
          videos: detail.videos,
        ),
      );
    } on PlaylistFailure catch (e) {
      debugPrint('[PlaylistBloc] Failed for ${event.playlistId}: ${e.message}');
      emit(
        state.copyWith(status: PlaylistStatus.failure, errorMessage: e.message),
      );
    } catch (e) {
      debugPrint('[PlaylistBloc] Error for ${event.playlistId}: $e');
      emit(
        state.copyWith(
          status: PlaylistStatus.failure,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  Future<void> _onNextPage(
    PlaylistNextPageRequested event,
    Emitter<PlaylistState> emit,
  ) async {
    final detail = state.detail;
    final token = detail?.continuationToken;
    if (detail == null || token == null || state.isLoadingMore) return;

    emit(state.copyWith(isLoadingMore: true));
    try {
      final next = await repository.fetchNextPage(
        playlistId: state.playlistId,
        token: token,
      );

      final seen = state.videos.map((v) => v.videoId).toSet();
      final merged = [
        ...state.videos,
        ...next.where((v) => v.videoId.isNotEmpty && !seen.contains(v.videoId)),
      ];

      // Keep the remaining token; the continuation response does not return
      // a new one for playlist pages, so track exhaustion via empty pages.
      emit(
        state.copyWith(
          isLoadingMore: false,
          videos: merged,
          detail: next.isEmpty
              ? PlaylistDetail(
                  playlistId: detail.playlistId,
                  title: detail.title,
                  author: detail.author,
                  videoCountLabel: detail.videoCountLabel,
                  thumbnailUrl: detail.thumbnailUrl,
                  description: detail.description,
                  videos: detail.videos,
                  continuationToken: null,
                )
              : detail,
        ),
      );
    } catch (e) {
      debugPrint('[PlaylistBloc] NextPage failed: $e');
      emit(state.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onRetry(
    PlaylistRetryRequested event,
    Emitter<PlaylistState> emit,
  ) async {
    add(PlaylistRequested(event.playlistId));
  }
}
