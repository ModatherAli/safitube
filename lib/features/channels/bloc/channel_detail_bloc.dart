import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/channel_repository.dart';
import 'channel_detail_event.dart';
import 'channel_detail_state.dart';

class ChannelDetailBloc extends Bloc<ChannelDetailEvent, ChannelDetailState> {
  ChannelDetailBloc({required this.repository})
    : super(const ChannelDetailState()) {
    on<ChannelDetailRequested>(_onRequested);
    on<ChannelDetailRefreshRequested>(_onRefresh);
  }

  final ChannelRepository repository;

  Future<void> _onRequested(
    ChannelDetailRequested event,
    Emitter<ChannelDetailState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ChannelDetailStatus.loading,
        channelId: event.channelId,
        errorMessage: null,
      ),
    );

    try {
      // 1. Fetch channel detail first
      final detail = await repository.getChannel(event.channelId);

      // 2. Fetch content tabs concurrently
      final videosFuture = repository.getVideos(event.channelId);
      final shortsFuture = repository.getShorts(event.channelId);
      final streamsFuture = repository.getStreams(event.channelId);
      final playlistsFuture = repository.getPlaylists(event.channelId);

      final videos = await videosFuture;
      final shorts = await shortsFuture;
      final streams = await streamsFuture;
      final playlists = await playlistsFuture;

      emit(
        state.copyWith(
          status: ChannelDetailStatus.success,
          detail: detail,
          videos: videos,
          shorts: shorts,
          streams: streams,
          playlists: playlists,
        ),
      );
    } on ChannelFailure catch (e) {
      debugPrint(
        '[ChannelDetailBloc] Requested failed for ${event.channelId}: ${e.message}',
      );
      emit(
        state.copyWith(
          status: ChannelDetailStatus.failure,
          errorMessage: e.message,
        ),
      );
    } catch (e) {
      debugPrint(
        '[ChannelDetailBloc] Requested error for ${event.channelId}: $e',
      );
      emit(
        state.copyWith(
          status: ChannelDetailStatus.failure,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  Future<void> _onRefresh(
    ChannelDetailRefreshRequested event,
    Emitter<ChannelDetailState> emit,
  ) async {
    add(ChannelDetailRequested(event.channelId));
  }
}
