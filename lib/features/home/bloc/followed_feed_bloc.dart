import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/app_failure.dart';
import '../../../domain/entities/channel.dart';
import '../../../domain/entities/saved_channel.dart';
import '../../../domain/repositories/channel_repository.dart';
import '../../../domain/repositories/subscription_repository.dart';
import 'followed_feed_event.dart';
import 'followed_feed_state.dart';

/// "Latest from your channels" for the Discover tab.
///
/// Strictly chronological and capped: one recent-videos fetch per followed
/// channel (all cached by the repository), merged by publish date. This is
/// user-controlled content only — there is no algorithm and no infinite
/// scroll.
class FollowedFeedBloc extends Bloc<FollowedFeedEvent, FollowedFeedState> {
  FollowedFeedBloc({
    required SubscriptionRepository subscriptionRepository,
    required ChannelRepository channelRepository,
    this.maxVideos = 24,
  }) : _subscriptions = subscriptionRepository,
       _channels = channelRepository,
       super(const FollowedFeedState()) {
    on<FollowedFeedRequested>(_onRequested);
    on<FollowedFeedRefreshRequested>(_onRefresh);
  }

  final SubscriptionRepository _subscriptions;
  final ChannelRepository _channels;

  /// Feed size cap — enough for a calm scroll, small enough that one fetch
  /// per channel suffices.
  final int maxVideos;

  int _generation = 0;

  Future<void> _onRequested(
    FollowedFeedRequested event,
    Emitter<FollowedFeedState> emit,
  ) async {
    final generation = ++_generation;
    if (state.status == FollowedFeedStatus.initial ||
        state.status == FollowedFeedStatus.failure) {
      emit(state.copyWith(status: FollowedFeedStatus.loading));
    }

    try {
      final channels = await _subscriptions.loadAll();
      if (generation != _generation || isClosed) return;
      if (channels.isEmpty) {
        emit(
          state.copyWith(
            status: FollowedFeedStatus.loaded,
            videos: const [],
            isRefreshing: false,
          ),
        );
        return;
      }

      // First page of each channel's uploads, fetched concurrently (cached
      // by the repository for the session). One broken channel must not
      // sink the whole feed.
      final results = await Future.wait<({SavedChannel channel, ChannelVideoPage page})>(
        channels.map((c) async {
          try {
            return (channel: c, page: await _channels.getVideos(c.channelId));
          } catch (e) {
            debugPrint('[FollowedFeedBloc] ${c.channelId} failed: $e');
            return (channel: c, page: const ChannelVideoPage());
          }
        }),
      );
      if (generation != _generation || isClosed) return;

      final videos = <FeedVideo>[];
      for (final result in results) {
        final channel = result.channel;
        final page = result.page;
        for (final v in page.items) {
          if (v.videoId.isEmpty) continue;
          videos.add(
            FeedVideo(
              videoId: v.videoId,
              title: v.title,
              channelId: channel.channelId,
              channelTitle: channel.title,
              thumbnailUrl: v.thumbnailUrl,
              durationLabel: v.durationLabel,
              uploadDateLabel: v.uploadDateLabel,
              publishedAt: v.publishedAt,
            ),
          );
        }
      }
      videos.sort(_compareByDate);

      emit(
        state.copyWith(
          status: FollowedFeedStatus.loaded,
          videos: videos.take(maxVideos).toList(),
          isRefreshing: false,
          clearError: true,
        ),
      );
    } on AppFailure catch (e) {
      debugPrint('[FollowedFeedBloc] Failed: ${e.message}');
      if (generation != _generation || isClosed) return;
      emit(
        state.copyWith(
          status: FollowedFeedStatus.failure,
          errorMessage: e.message,
          isRefreshing: false,
        ),
      );
    } catch (e) {
      debugPrint('[FollowedFeedBloc] Error: $e');
      if (generation != _generation || isClosed) return;
      emit(
        state.copyWith(
          status: FollowedFeedStatus.failure,
          errorMessage: AppFailure.from(e).message,
          isRefreshing: false,
        ),
      );
    }
  }

  Future<void> _onRefresh(
    FollowedFeedRefreshRequested event,
    Emitter<FollowedFeedState> emit,
  ) async {
    emit(state.copyWith(isRefreshing: true));
    return _onRequested(const FollowedFeedRequested(), emit);
  }

  int _compareByDate(FeedVideo a, FeedVideo b) {
    final ad = a.publishedAt;
    final bd = b.publishedAt;
    if (ad == null && bd == null) return 0;
    if (ad == null) return 1; // undated items sink
    if (bd == null) return -1;
    return bd.compareTo(ad);
  }
}
