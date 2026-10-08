import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/app_failure.dart';
import '../../../domain/repositories/watch_later_repository.dart';
import 'watch_later_event.dart';
import 'watch_later_state.dart';

/// The user's Watch Later list. Adds are idempotent (keyed by videoId) and
/// the source of truth is always the repository — a failed add can never
/// make the UI believe something was saved when it wasn't.
class WatchLaterBloc extends Bloc<WatchLaterEvent, WatchLaterState> {
  WatchLaterBloc({required this.repository}) : super(const WatchLaterState()) {
    on<WatchLaterLoadRequested>(_onLoad);
    on<WatchLaterToggled>(_onToggle);
    on<WatchLaterRemoveRequested>(_onRemove);
  }

  final WatchLaterRepository repository;

  Future<void> _onLoad(
    WatchLaterLoadRequested event,
    Emitter<WatchLaterState> emit,
  ) async {
    emit(state.copyWith(status: WatchLaterStatus.loading));
    try {
      final videos = await repository.loadAll();
      emit(
        state.copyWith(status: WatchLaterStatus.loaded, videos: videos),
      );
    } catch (e) {
      debugPrint('[WatchLaterBloc] Load failed: $e');
      emit(
        state.copyWith(
          status: WatchLaterStatus.failure,
          errorMessage: AppFailure.from(e).message,
        ),
      );
    }
  }

  Future<void> _onToggle(
    WatchLaterToggled event,
    Emitter<WatchLaterState> emit,
  ) async {
    final video = event.video;
    try {
      if (await repository.contains(video.videoId)) {
        await repository.remove(video.videoId);
      } else {
        await repository.add(video);
      }
      final videos = await repository.loadAll();
      emit(state.copyWith(status: WatchLaterStatus.loaded, videos: videos));
    } catch (e) {
      debugPrint('[WatchLaterBloc] Toggle failed for ${video.videoId}: $e');
      emit(
        state.copyWith(
          status: WatchLaterStatus.loaded,
          errorMessage: AppFailure.from(e).message,
        ),
      );
    }
  }

  Future<void> _onRemove(
    WatchLaterRemoveRequested event,
    Emitter<WatchLaterState> emit,
  ) async {
    try {
      await repository.remove(event.videoId);
      final videos = await repository.loadAll();
      emit(state.copyWith(status: WatchLaterStatus.loaded, videos: videos));
    } catch (e) {
      debugPrint('[WatchLaterBloc] Remove failed for ${event.videoId}: $e');
      emit(
        state.copyWith(
          status: WatchLaterStatus.loaded,
          errorMessage: AppFailure.from(e).message,
        ),
      );
    }
  }
}
