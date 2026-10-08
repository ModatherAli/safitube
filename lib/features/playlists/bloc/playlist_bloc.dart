import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/app_failure.dart';
import '../../../domain/repositories/playlist_repository.dart';
import 'playlist_event.dart';
import 'playlist_state.dart';

/// Loads a playlist and paginates its videos.
///
/// A generation counter guards against the classic stale-write race: opening
/// playlist B while playlist A's next page is in flight must never merge A's
/// videos (or A's continuation token) into B's state.
class PlaylistBloc extends Bloc<PlaylistEvent, PlaylistState> {
  PlaylistBloc({required this.repository}) : super(const PlaylistState()) {
    on<PlaylistRequested>(_onRequested);
    on<PlaylistRetryRequested>(_onRetry);
    on<PlaylistNextPageRequested>(
      _onNextPage,
      // Serialize page-loads; the isLoadingMore guard rejects duplicates.
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
  }

  final PlaylistRepository repository;

  int _generation = 0;

  Future<void> _onRequested(
    PlaylistRequested event,
    Emitter<PlaylistState> emit,
  ) async {
    final generation = ++_generation;
    emit(
      state.copyWith(
        status: PlaylistStatus.loading,
        playlistId: event.playlistId,
        videos: const [],
        clearDetail: true,
        clearToken: true,
        clearError: true,
      ),
    );

    try {
      final detail = await repository.getPlaylist(event.playlistId);
      if (generation != _generation || isClosed) return;
      emit(
        state.copyWith(
          status: PlaylistStatus.success,
          detail: detail,
          videos: detail.videos,
          continuationToken: detail.continuationToken,
          clearToken: detail.continuationToken == null,
        ),
      );
    } on AppFailure catch (e) {
      debugPrint('[PlaylistBloc] Failed for ${event.playlistId}: ${e.message}');
      if (generation != _generation || isClosed) return;
      emit(
        state.copyWith(status: PlaylistStatus.failure, errorMessage: e.message),
      );
    } catch (e) {
      debugPrint('[PlaylistBloc] Error for ${event.playlistId}: $e');
      if (generation != _generation || isClosed) return;
      emit(
        state.copyWith(
          status: PlaylistStatus.failure,
          errorMessage: AppFailure.from(e).message,
        ),
      );
    }
  }

  Future<void> _onNextPage(
    PlaylistNextPageRequested event,
    Emitter<PlaylistState> emit,
  ) async {
    final generation = _generation;
    final playlistId = state.playlistId;
    final token = state.continuationToken;
    if (playlistId.isEmpty ||
        token == null ||
        state.isLoadingMore ||
        state.status != PlaylistStatus.success) {
      return;
    }

    emit(state.copyWith(isLoadingMore: true));
    try {
      final page = await repository.fetchNextPage(playlistId: playlistId);
      if (generation != _generation || isClosed) return;

      final seen = state.videos.map((v) => v.videoId).toSet();
      final merged = [
        ...state.videos,
        ...page.items.where(
          (v) => v.videoId.isNotEmpty && !seen.contains(v.videoId),
        ),
      ];

      // A null continuation token means the playlist is exhausted.
      emit(
        state.copyWith(
          isLoadingMore: false,
          videos: merged,
          continuationToken: page.continuationToken,
          clearToken: !page.hasMore,
          clearError: true,
        ),
      );
    } on AppFailure catch (e) {
      debugPrint('[PlaylistBloc] NextPage failed: ${e.message}');
      if (generation != _generation || isClosed) return;
      // Keep the token so further scrolling (or a refresh) can retry.
      emit(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: e.message,
        ),
      );
    } catch (e) {
      debugPrint('[PlaylistBloc] NextPage failed: $e');
      if (generation != _generation || isClosed) return;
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
