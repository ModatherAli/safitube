import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/playlist_repository.dart';
import 'playlist_event.dart';
import 'playlist_state.dart';

class PlaylistBloc extends Bloc<PlaylistEvent, PlaylistState> {
  PlaylistBloc({required this._repository}) : super(const PlaylistState()) {
    on<PlaylistRequested>(_onRequested);
    on<PlaylistRetryRequested>(_onRetry);
  }

  final PlaylistRepository _repository;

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
      final detail = await _repository.getPlaylist(event.playlistId);
      emit(state.copyWith(status: PlaylistStatus.success, detail: detail));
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

  Future<void> _onRetry(
    PlaylistRetryRequested event,
    Emitter<PlaylistState> emit,
  ) async {
    add(PlaylistRequested(event.playlistId));
  }
}
