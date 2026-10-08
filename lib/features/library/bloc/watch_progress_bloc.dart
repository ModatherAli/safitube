import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/repositories/watch_progress_repository.dart';
import 'watch_progress_event.dart';
import 'watch_progress_state.dart';

/// "Continue watching" — persisted playback positions, newest first.
/// The playback session writes progress; this bloc only reads and clears.
class WatchProgressBloc
    extends Bloc<WatchProgressEvent, WatchProgressState> {
  WatchProgressBloc({required this.repository})
    : super(const WatchProgressState()) {
    on<WatchProgressLoadRequested>(_onLoad);
    on<WatchProgressRemoveRequested>(_onRemove);
  }

  final WatchProgressRepository repository;

  Future<void> _onLoad(
    WatchProgressLoadRequested event,
    Emitter<WatchProgressState> emit,
  ) async {
    try {
      final all = await repository.loadAll();
      emit(
        state.copyWith(
          status: WatchProgressStatus.loaded,
          entries: all.where((e) => e.isResumable).toList(),
        ),
      );
    } catch (_) {
      // Continue-watching is supplementary; never surface a failure state.
      emit(state.copyWith(status: WatchProgressStatus.loaded));
    }
  }

  Future<void> _onRemove(
    WatchProgressRemoveRequested event,
    Emitter<WatchProgressState> emit,
  ) async {
    await repository.remove(event.videoId);
    final all = await repository.loadAll();
    emit(
      state.copyWith(
        entries: all.where((e) => e.isResumable).toList(),
      ),
    );
  }
}
