import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/saved_channels_repository.dart';
import 'saved_channels_event.dart';
import 'saved_channels_state.dart';

class SavedChannelsBloc extends Bloc<SavedChannelsEvent, SavedChannelsState> {
  SavedChannelsBloc({required this._repository})
    : super(const SavedChannelsState()) {
    on<SavedChannelsLoadRequested>(_onLoad);
    on<SaveChannelRequested>(_onSave);
    on<RemoveChannelRequested>(_onRemove);
  }

  final SavedChannelsRepository _repository;

  Future<void> _onLoad(
    SavedChannelsLoadRequested event,
    Emitter<SavedChannelsState> emit,
  ) async {
    emit(state.copyWith(status: SavedChannelsStatus.loading));

    try {
      final channels = await _repository.loadAll();
      emit(
        state.copyWith(status: SavedChannelsStatus.success, channels: channels),
      );
    } catch (e) {
      debugPrint('[SavedChannelsBloc] Load failed: $e');
      emit(
        state.copyWith(
          status: SavedChannelsStatus.failure,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  Future<void> _onSave(
    SaveChannelRequested event,
    Emitter<SavedChannelsState> emit,
  ) async {
    if (state.isSaved(event.channel.channelId)) return;

    try {
      await _repository.save(event.channel);
      // Recompute from the repository instead of the current state: two
      // concurrent saves of different channels must both survive.
      final channels = await _repository.loadAll();
      emit(
        state.copyWith(
          status: SavedChannelsStatus.success,
          channels: channels,
        ),
      );
    } catch (e) {
      debugPrint(
        '[SavedChannelsBloc] Save failed for ${event.channel.channelId}: $e',
      );
      emit(
        state.copyWith(
          status: SavedChannelsStatus.failure,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  Future<void> _onRemove(
    RemoveChannelRequested event,
    Emitter<SavedChannelsState> emit,
  ) async {
    if (!state.isSaved(event.channelId)) return;

    try {
      await _repository.remove(event.channelId);
      final channels = await _repository.loadAll();
      emit(
        state.copyWith(
          status: SavedChannelsStatus.success,
          channels: channels,
        ),
      );
    } catch (e) {
      debugPrint(
        '[SavedChannelsBloc] Remove failed for ${event.channelId}: $e',
      );
      emit(
        state.copyWith(
          status: SavedChannelsStatus.failure,
          errorMessage: e.toString(),
        ),
      );
    }
  }
}
