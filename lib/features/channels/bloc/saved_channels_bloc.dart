import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/app_failure.dart';
import '../../../domain/repositories/subscription_repository.dart';
import '../../../domain/usecases/resolve_subscription.dart';
import 'saved_channels_event.dart';
import 'saved_channels_state.dart';

/// The user's followed channels.
///
/// Saving resolves missing channel art ([ResolveSubscription]) so channels
/// subscribed from the player never show placeholder avatars in the grid.
class SavedChannelsBloc extends Bloc<SavedChannelsEvent, SavedChannelsState> {
  SavedChannelsBloc({
    required this.repository,
    required this.resolveSubscription,
  }) : super(const SavedChannelsState()) {
    on<SavedChannelsLoadRequested>(_onLoad);
    on<SaveChannelRequested>(_onSave);
    on<RemoveChannelRequested>(_onRemove);
  }

  final SubscriptionRepository repository;
  final ResolveSubscription resolveSubscription;

  Future<void> _onLoad(
    SavedChannelsLoadRequested event,
    Emitter<SavedChannelsState> emit,
  ) async {
    emit(state.copyWith(status: SavedChannelsStatus.loading));

    try {
      final channels = await repository.loadAll();
      emit(
        state.copyWith(status: SavedChannelsStatus.success, channels: channels),
      );
    } catch (e) {
      debugPrint('[SavedChannelsBloc] Load failed: $e');
      emit(
        state.copyWith(
          status: SavedChannelsStatus.failure,
          errorMessage: AppFailure.from(e).message,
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
      final channel = await resolveSubscription(event.channel);
      await repository.save(channel);
      // Recompute from the repository instead of the current state: two
      // concurrent saves of different channels must both survive.
      final channels = await repository.loadAll();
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
          errorMessage: AppFailure.from(e).message,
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
      await repository.remove(event.channelId);
      final channels = await repository.loadAll();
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
          errorMessage: AppFailure.from(e).message,
        ),
      );
    }
  }
}
