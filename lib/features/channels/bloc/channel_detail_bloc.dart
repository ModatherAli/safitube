import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/response_cache.dart';
import '../../../domain/entities/channel.dart';
import '../../../domain/repositories/channel_repository.dart';
import 'channel_detail_event.dart';
import 'channel_detail_state.dart';

/// Loads a channel's header plus the first page of every advertised tab.
///
/// Two protections against YouTube's latency and flakiness:
///  - stale-while-revalidate: cached header/tab data is emitted immediately
///    (flagged as refreshing) while a fresh fetch runs;
///  - request generations: switching channels mid-flight can never let an
///    old channel's response write into the new channel's state.
class ChannelDetailBloc extends Bloc<ChannelDetailEvent, ChannelDetailState> {
  ChannelDetailBloc({
    required this.repository,
    ResponseCache? cache,
  }) : _cache = cache ?? ResponseCache(),
       super(const ChannelDetailState()) {
    on<ChannelDetailRequested>(_onRequested);
    on<ChannelTabNextPageRequested>(_onNextPage);
    on<ChannelTabSortChanged>(_onSortChanged);
    on<ChannelDetailRefreshRequested>(_onRefresh);
  }

  final ChannelRepository repository;
  final ResponseCache _cache;

  /// Incremented on every channel switch; in-flight work compares against
  /// it before emitting so stale responses are discarded.
  int _generation = 0;

  int get _nextGeneration => ++_generation;

  Future<void> _onRequested(
    ChannelDetailRequested event,
    Emitter<ChannelDetailState> emit,
  ) async {
    final generation = _nextGeneration;
    void stale() {
      if (generation != _generation || isClosed) {
        throw _StaleRequest();
      }
    }

    emit(
      state.copyWith(
        status: ChannelDetailStatus.loading,
        channelId: event.channelId,
        errorMessage: null,
      ),
    );

    // Stale-while-revalidate: render cached data (if any) immediately.
    final cachedDetail = _cache.peek<ChannelDetail>(
      ChannelCacheKeys.header(event.channelId),
    );
    if (cachedDetail != null && cachedDetail.value.channelId == event.channelId) {
      emit(
        state.copyWith(
          status: ChannelDetailStatus.success,
          detail: cachedDetail.value,
          isRefreshing: true,
          errorMessage: null,
        ),
      );
    }

    try {
      final detail = await repository.getChannel(event.channelId);
      stale();

      // Fetch the first page of every content tab concurrently.
      final videos = await repository.getVideos(event.channelId);
      final shorts = await repository.getShorts(event.channelId);
      final streams = await repository.getStreams(event.channelId);
      final playlists = await repository.getPlaylists(event.channelId);
      stale();

      emit(
        state.copyWith(
          status: ChannelDetailStatus.success,
          detail: detail,
          videos: ChannelTabData(
            items: videos.items,
            sortChips: videos.sortChips,
            continuationToken: videos.continuationToken,
          ),
          shorts: ChannelTabData(
            items: shorts.items,
            sortChips: shorts.sortChips,
            continuationToken: shorts.continuationToken,
          ),
          streams: ChannelTabData(
            items: streams.items,
            sortChips: streams.sortChips,
            continuationToken: streams.continuationToken,
          ),
          playlists: ChannelPlaylistTabData(
            items: playlists.items,
            continuationToken: playlists.continuationToken,
          ),
          isRefreshing: false,
        ),
      );
    } on _StaleRequest {
      // A newer channel superseded this request.
    } on AppFailure catch (e) {
      debugPrint(
        '[ChannelDetailBloc] Requested failed for ${event.channelId}: ${e.message}',
      );
      if (cachedDetail != null && !isClosed && generation == _generation) {
        // Keep showing cached content; the refresh failed silently.
        return;
      }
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
      final failure = AppFailure.from(e);
      if (cachedDetail != null && !isClosed && generation == _generation) {
        return;
      }
      emit(
        state.copyWith(
          status: ChannelDetailStatus.failure,
          errorMessage: failure.message,
        ),
      );
    }
  }

  Future<void> _onNextPage(
    ChannelTabNextPageRequested event,
    Emitter<ChannelDetailState> emit,
  ) async {
    final generation = _generation;
    if (event.tab == ChannelTab.playlists) {
      await _loadPlaylistsNextPage(emit, generation);
    } else {
      await _loadVideoTabNextPage(event.tab, emit, generation);
    }
  }

  bool _isStale(int generation) => generation != _generation || isClosed;

  Future<void> _loadVideoTabNextPage(
    ChannelTab tab,
    Emitter<ChannelDetailState> emit,
    int generation,
  ) async {
    final data = state.tabData(tab);
    final token = data.continuationToken;
    if (token == null || data.isLoadingMore) return;

    emit(state.withTabData(tab, data.copyWith(isLoadingMore: true)));
    try {
      final page = await repository.fetchVideoPage(token: token);
      if (_isStale(generation)) return;
      final merged = _mergeVideos(data.items, page.items);
      final sorted = data.selectedSort == null || data.sortChips.isNotEmpty
          ? merged
          : _sortVideos(merged, data.selectedSort!);
      emit(
        state.withTabData(
          tab,
          data.copyWith(
            items: sorted,
            sortChips: page.sortChips.isNotEmpty ? page.sortChips : null,
            continuationToken: page.continuationToken,
            clearToken: !page.hasMore,
            isLoadingMore: false,
          ),
        ),
      );
    } on AppFailure catch (e) {
      debugPrint('[ChannelDetailBloc] NextPage($tab) failed: ${e.message}');
      if (_isStale(generation)) return;
      emit(
        state.withTabData(
          tab,
          data.copyWith(isLoadingMore: false, error: e.message),
        ),
      );
    } catch (e) {
      debugPrint('[ChannelDetailBloc] NextPage($tab) failed: $e');
      if (_isStale(generation)) return;
      emit(
        state.withTabData(
          tab,
          data.copyWith(
            isLoadingMore: false,
            error: AppFailure.from(e).message,
          ),
        ),
      );
    }
  }

  Future<void> _loadPlaylistsNextPage(
    Emitter<ChannelDetailState> emit,
    int generation,
  ) async {
    final data = state.playlists;
    final token = data.continuationToken;
    if (token == null || data.isLoadingMore) return;

    emit(state.copyWith(playlists: data.copyWith(isLoadingMore: true)));
    try {
      final page = await repository.fetchPlaylistPage(token: token);
      if (_isStale(generation)) return;
      final merged = _mergePlaylists(data.items, page.items);
      emit(
        state.copyWith(
          playlists: data.copyWith(
            items: merged,
            continuationToken: page.continuationToken,
            clearToken: !page.hasMore,
            isLoadingMore: false,
          ),
        ),
      );
    } catch (e) {
      debugPrint('[ChannelDetailBloc] NextPage(playlists) failed: $e');
      if (_isStale(generation)) return;
      emit(
        state.copyWith(
          playlists: data.copyWith(
            isLoadingMore: false,
            error: AppFailure.from(e).message,
          ),
        ),
      );
    }
  }

  Future<void> _onSortChanged(
    ChannelTabSortChanged event,
    Emitter<ChannelDetailState> emit,
  ) async {
    if (event.tab == ChannelTab.playlists) return; // playlists have no sort

    final generation = _generation;
    final data = state.tabData(event.tab);
    if (data.selectedSort == event.sort && data.items.isNotEmpty) return;

    // Show an in-tab loading state with the cleared list.
    emit(
      state.withTabData(
        event.tab,
        data.copyWith(
          selectedSort: event.sort,
          items: const [],
          clearToken: true,
          isLoading: true,
        ),
      ),
    );

    try {
      // Prefer YouTube's server-side sort chip when the tab exposes one.
      final chip = _chipFor(data.sortChips, event.sort);
      final page = chip != null
          ? await repository.fetchVideoPage(token: chip.token)
          : await _refetchDefaultTab(event.tab);
      if (_isStale(generation)) return;

      final items = chip == null && event.sort != ChannelSortOption.latest
          ? _sortVideos(page.items, event.sort)
          : page.items;

      final current = state.tabData(event.tab);
      emit(
        state.withTabData(
          event.tab,
          current.copyWith(
            items: items,
            sortChips: page.sortChips.isNotEmpty
                ? page.sortChips
                : current.sortChips,
            continuationToken: page.continuationToken,
            clearToken: !page.hasMore,
            isLoading: false,
          ),
        ),
      );
    } catch (e) {
      debugPrint('[ChannelDetailBloc] SortChanged(${event.tab}) failed: $e');
      if (_isStale(generation)) return;
      final current = state.tabData(event.tab);
      emit(
        state.withTabData(
          event.tab,
          current.copyWith(isLoading: false, selectedSort: null),
        ),
      );
    }
  }

  /// Server-side sort chip matching YouTube's labels.
  ChannelSortChip? _chipFor(
    List<ChannelSortChip> chips,
    ChannelSortOption sort,
  ) {
    for (final chip in chips) {
      final label = chip.label.toLowerCase();
      final matches = switch (sort) {
        ChannelSortOption.latest =>
          label.contains('latest') || label.contains('newest'),
        ChannelSortOption.popular => label.contains('popular'),
        ChannelSortOption.oldest => label.contains('oldest'),
      };
      if (matches) return chip;
    }
    return null;
  }

  Future<ChannelVideoPage> _refetchDefaultTab(ChannelTab tab) => switch (tab) {
    ChannelTab.shorts => repository.getShorts(state.channelId),
    ChannelTab.streams => repository.getStreams(state.channelId),
    _ => repository.getVideos(state.channelId),
  };

  List<ChannelVideoItem> _mergeVideos(
    List<ChannelVideoItem> existing,
    List<ChannelVideoItem> incoming,
  ) {
    final seen = existing.map((e) => e.videoId).toSet();
    return [
      ...existing,
      ...incoming.where(
        (v) => v.videoId.isNotEmpty && !seen.contains(v.videoId),
      ),
    ];
  }

  List<ChannelPlaylistItem> _mergePlaylists(
    List<ChannelPlaylistItem> existing,
    List<ChannelPlaylistItem> incoming,
  ) {
    final seen = existing.map((e) => e.playlistId).toSet();
    return [
      ...existing,
      ...incoming.where(
        (p) => p.playlistId.isNotEmpty && !seen.contains(p.playlistId),
      ),
    ];
  }

  /// Client-side sort fallback when the tab exposes no server chips.
  List<ChannelVideoItem> _sortVideos(
    List<ChannelVideoItem> items,
    ChannelSortOption sort,
  ) {
    final list = [...items];
    switch (sort) {
      case ChannelSortOption.popular:
        list.sort((a, b) => (b.viewCount ?? 0).compareTo(a.viewCount ?? 0));
      case ChannelSortOption.oldest:
        list.sort(_comparePublished(ascending: true));
      case ChannelSortOption.latest:
        list.sort(_comparePublished(ascending: false));
    }
    return list;
  }

  int Function(ChannelVideoItem, ChannelVideoItem) _comparePublished({
    required bool ascending,
  }) {
    return (a, b) {
      final ad = a.publishedAt;
      final bd = b.publishedAt;
      if (ad == null && bd == null) return 0;
      if (ad == null) return 1; // unparsable dates sink to the bottom
      if (bd == null) return -1;
      return ascending ? ad.compareTo(bd) : bd.compareTo(ad);
    };
  }

  Future<void> _onRefresh(
    ChannelDetailRefreshRequested event,
    Emitter<ChannelDetailState> emit,
  ) async {
    // Force a real network pass: drop this channel's cached pages first.
    _cache.invalidate(ChannelCacheKeys.header(event.channelId));
    _cache.invalidate(ChannelCacheKeys.videos(event.channelId));
    _cache.invalidate(ChannelCacheKeys.shorts(event.channelId));
    _cache.invalidate(ChannelCacheKeys.streams(event.channelId));
    _cache.invalidate(ChannelCacheKeys.playlists(event.channelId));
    add(ChannelDetailRequested(event.channelId));
  }
}

/// Internal signal that a newer request superseded the in-flight one.
class _StaleRequest implements Exception {
  const _StaleRequest();
}
