import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/app_failure.dart';
import '../../../domain/repositories/video_repository.dart';
import 'player_event.dart';
import 'player_state.dart';

/// Loads everything a video needs: metadata, playable stream URL and
/// related videos (fetched concurrently so one slow call doesn't block the
/// others). Download formats come with the detail payload.
class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  PlayerBloc({required this.repository}) : super(const PlayerState()) {
    on<PlayerRequested>(_onRequested);
    on<PlayerRetryRequested>(_onRetry);
  }

  final VideoRepository repository;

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
      final results = await (
        repository.getVideo(event.videoId),
        repository.getWatchUrl(event.videoId),
        repository.getRelatedVideos(event.videoId),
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
    } on AppFailure catch (e) {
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
          errorMessage: AppFailure.from(e).message,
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
