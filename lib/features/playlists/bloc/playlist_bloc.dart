import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/playlist_repository.dart';
import 'playlist_event.dart';
import 'playlist_state.dart';

class PlaylistBloc extends Bloc<PlaylistEvent, PlaylistState> {
  PlaylistBloc({required this.repository}) : super(const PlaylistState()) {
    on<PlaylistRequested>(_onRequested);
    on<PlaylistRetryRequested>(_onRetry);
    on<PlaylistNextPageRequested>(
      _onNextPage,
      // Prevent overlapping page-load events.
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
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
        clearError: true,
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
      final page = await repository.fetchNextPage(
        playlistId: state.playlistId,
        token: token,
      );

      final seen = state.videos.map((v) => v.videoId).toSet();
      final merged = [
        ...state.videos,
        ...page.items.where(
          (v) => v.videoId.isNotEmpty && !seen.contains(v.videoId),
        ),
      ];

      // The continuation response returns a fresh token; null means the
      // playlist is exhausted.
      emit(
        state.copyWith(
          isLoadingMore: false,
          videos: merged,
          detail: detail.copyWith(continuationToken: page.continuationToken),
          clearError: true,
        ),
      );
    } on PlaylistFailure catch (e) {
      debugPrint('[PlaylistBloc] NextPage failed: ${e.message}');
      // Keep the token so further scrolling (or a refresh) can retry.
      emit(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: e.message,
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

  @override
  Future<void> close() {
    repository.dispose();
    return super.close();
  }
}
