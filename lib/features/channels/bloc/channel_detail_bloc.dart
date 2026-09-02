import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/channel_repository.dart';
import '../data/models/channel_detail.dart';
import 'channel_detail_event.dart';
import 'channel_detail_state.dart';

class ChannelDetailBloc extends Bloc<ChannelDetailEvent, ChannelDetailState> {
  ChannelDetailBloc({required this.repository})
    : super(const ChannelDetailState()) {
    on<ChannelDetailRequested>(_onRequested);
    on<ChannelTabNextPageRequested>(_onNextPage);
    on<ChannelTabSortChanged>(_onSortChanged);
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
      // 1. Fetch channel detail first (also parses the available tab strip)
      final detail = await repository.getChannel(event.channelId);
      if (isClosed) return;

      // 2. Fetch the first page of every content tab concurrently
      final videosFuture = repository.getVideos(event.channelId);
      final shortsFuture = repository.getShorts(event.channelId);
      final streamsFuture = repository.getStreams(event.channelId);
      final playlistsFuture = repository.getPlaylists(event.channelId);

      final videos = await videosFuture;
      final shorts = await shortsFuture;
      final streams = await streamsFuture;
      final playlists = await playlistsFuture;
      if (isClosed) return;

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

  Future<void> _onNextPage(
    ChannelTabNextPageRequested event,
    Emitter<ChannelDetailState> emit,
  ) async {
    if (event.tab == ChannelTab.playlists) {
      await _loadPlaylistsNextPage(emit);
    } else {
      await _loadVideoTabNextPage(event.tab, emit);
    }
  }

  Future<void> _loadVideoTabNextPage(
    ChannelTab tab,
    Emitter<ChannelDetailState> emit,
  ) async {
    final data = state.tabData(tab);
    final token = data.continuationToken;
    if (token == null || data.isLoadingMore) return;

    emit(state.withTabData(tab, data.copyWith(isLoadingMore: true)));
    try {
      final page = await repository.fetchVideoPage(token: token);
      if (isClosed) return;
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
    } catch (e) {
      debugPrint('[ChannelDetailBloc] NextPage($tab) failed: $e');
      emit(state.withTabData(tab, data.copyWith(isLoadingMore: false)));
    }
  }

  Future<void> _loadPlaylistsNextPage(Emitter<ChannelDetailState> emit) async {
    final data = state.playlists;
    final token = data.continuationToken;
    if (token == null || data.isLoadingMore) return;

    emit(state.copyWith(playlists: data.copyWith(isLoadingMore: true)));
    try {
      final page = await repository.fetchPlaylistPage(token: token);
      if (isClosed) return;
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
      emit(state.copyWith(playlists: data.copyWith(isLoadingMore: false)));
    }
  }

  Future<void> _onSortChanged(
    ChannelTabSortChanged event,
    Emitter<ChannelDetailState> emit,
  ) async {
    if (event.tab == ChannelTab.playlists) return; // playlists have no sort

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
    add(ChannelDetailRequested(event.channelId));
  }

  @override
  Future<void> close() {
    repository.dispose();
    return super.close();
  }
}
