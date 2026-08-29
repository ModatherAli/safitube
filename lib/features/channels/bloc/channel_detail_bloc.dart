import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/channel_repository.dart';
import 'channel_detail_event.dart';
import 'channel_detail_state.dart';

class ChannelDetailBloc extends Bloc<ChannelDetailEvent, ChannelDetailState> {
  ChannelDetailBloc({required this._repository})
      : super(const ChannelDetailState()) {
    on<ChannelDetailRequested>(_onRequested);
    on<ChannelUploadsNextPageRequested>(_onNextPage);
    on<ChannelDetailRefreshRequested>(_onRefresh);
  }

  final ChannelRepository _repository;

  Future<void> _onRequested(
    ChannelDetailRequested event,
    Emitter<ChannelDetailState> emit,
  ) async {
    emit(state.copyWith(
      status: ChannelDetailStatus.loading,
      channelId: event.channelId,
      errorMessage: null,
    ));

    try {
      final detail = await _repository.getChannel(event.channelId);
      final uploadsList = await _repository.getUploads(event.channelId);
      final videos = uploadsList.toList();

      emit(state.copyWith(
        status: ChannelDetailStatus.success,
        detail: detail,
        videos: videos,
        uploadsList: uploadsList,
        hasMore: true,
      ));
    } on ChannelFailure catch (e) {
      debugPrint('[ChannelDetailBloc] Requested failed for ${event.channelId}: ${e.message}');
      emit(state.copyWith(
        status: ChannelDetailStatus.failure,
        errorMessage: e.message,
      ));
    } catch (e) {
      debugPrint('[ChannelDetailBloc] Requested error for ${event.channelId}: $e');
      emit(state.copyWith(
        status: ChannelDetailStatus.failure,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onNextPage(
    ChannelUploadsNextPageRequested event,
    Emitter<ChannelDetailState> emit,
  ) async {
    if (state.isLoadingMore || !state.hasMore || state.uploadsList == null) return;

    emit(state.copyWith(isLoadingMore: true));

    try {
      final next = await state.uploadsList!.nextPage();
      if (next == null) {
        emit(state.copyWith(isLoadingMore: false, hasMore: false));
        return;
      }
      final newVideos = next.toList();
      emit(state.copyWith(
        videos: [...state.videos, ...newVideos],
        uploadsList: next,
        isLoadingMore: false,
        hasMore: newVideos.isNotEmpty,
      ));
    } catch (e) {
      debugPrint('[ChannelDetailBloc] NextPage failed: $e');
      emit(state.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onRefresh(
    ChannelDetailRefreshRequested event,
    Emitter<ChannelDetailState> emit,
  ) async {
    add(ChannelDetailRequested(event.channelId));
  }
}
