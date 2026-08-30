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
        errorMessage: null,
      ),
    );

    try {
      final detail = await _repository.getVideo(event.videoId);
      final url = await _repository.getWatchUrl(event.videoId);
      final related = await _repository.getRelatedVideos(event.videoId);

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
      emit(
        state.copyWith(status: PlayerStatus.failure, errorMessage: e.message),
      );
    } catch (e) {
      debugPrint('[PlayerBloc] Error for ${event.videoId}: $e');
      emit(
        state.copyWith(
          status: PlayerStatus.failure,
          errorMessage: e.toString(),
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
