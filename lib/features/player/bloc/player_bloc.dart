import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/video_repository.dart';
import 'player_event.dart';
import 'player_state.dart';

class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  PlayerBloc({required this._repository}) : super(const PlayerState()) {
    on<PlayerRequested>(_onRequested);
    on<PlayerRetryRequested>(_onRetry);
  }

  final VideoRepository _repository;

  Future<void> _onRequested(
    PlayerRequested event,
    Emitter<PlayerState> emit,
  ) async {
    emit(
      state.copyWith(
        status: PlayerStatus.loading,
        videoId: event.videoId,
        clearDetail: true,
        clearError: true,
      ),
    );

    try {
      // Detail, watch URL and related videos are independent; run them
      // concurrently so one slow/failing call doesn't hide the others.
      final results = await (
        _repository.getVideo(event.videoId),
        _repository.getWatchUrl(event.videoId),
        _repository.getRelatedVideos(event.videoId),
      ).wait;
      if (isClosed) return;
      final (detail, url, related) = results;

      emit(
        state.copyWith(
          status: PlayerStatus.success,
          detail: detail,
          streamUrl: url,
          related: related,
        ),
      );
    } on VideoFailure catch (e) {
      debugPrint('[PlayerBloc] Failed for ${event.videoId}: ${e.message}');
      if (isClosed) return;
      emit(
        state.copyWith(status: PlayerStatus.failure, errorMessage: e.message),
      );
    } catch (e) {
      debugPrint('[PlayerBloc] Error for ${event.videoId}: $e');
      if (isClosed) return;
      emit(
        state.copyWith(
          status: PlayerStatus.failure,
          errorMessage: friendlyVideoError(e),
        ),
      );
    }
  }

  Future<void> _onRetry(
    PlayerRetryRequested event,
    Emitter<PlayerState> emit,
  ) async {
    add(PlayerRequested(event.videoId));
  }
}
