import 'package:equatable/equatable.dart';
import '../../../domain/entities/channel.dart';

enum ChannelDetailStatus { initial, loading, success, failure }

/// The paged content tabs of a channel. [playlists] is paged too but has no
/// sort options (playlists expose neither views nor dates).
enum ChannelTab { videos, shorts, streams, playlists }

/// Pagination + sort state of one video tab (Videos / Shorts / Live).
class ChannelTabData extends Equatable {
  const ChannelTabData({
    this.items = const [],
    this.sortChips = const [],
    this.continuationToken,
    this.selectedSort,
    this.isLoadingMore = false,
    this.isLoading = false,
    this.error,
  });

  final List<ChannelVideoItem> items;

  /// Server-side sort chips ("Latest", "Popular", "Oldest") if exposed.
  final List<ChannelSortChip> sortChips;

  /// Token of the next page in the currently selected sort order.
  final String? continuationToken;

  /// Sort currently applied (null = YouTube's default "Latest").
  final ChannelSortOption? selectedSort;

  final bool isLoadingMore;
  final bool isLoading;

  /// Set when the last page-load failed; the UI offers a retry.
  final String? error;

  bool get hasMore => continuationToken != null;

  ChannelTabData copyWith({
    List<ChannelVideoItem>? items,
    List<ChannelSortChip>? sortChips,
    String? continuationToken,
    bool clearToken = false,
    ChannelSortOption? selectedSort,
    bool? isLoadingMore,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return ChannelTabData(
      items: items ?? this.items,
      sortChips: sortChips ?? this.sortChips,
      continuationToken: clearToken
          ? null
          : (continuationToken ?? this.continuationToken),
      selectedSort: selectedSort ?? this.selectedSort,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => [
    items,
    sortChips,
    continuationToken,
    selectedSort,
    isLoadingMore,
    isLoading,
    error,
  ];
}

/// Pagination state of the playlists tab.
class ChannelPlaylistTabData extends Equatable {
  const ChannelPlaylistTabData({
    this.items = const [],
    this.continuationToken,
    this.isLoadingMore = false,
    this.isLoading = false,
    this.error,
  });

  final List<ChannelPlaylistItem> items;
  final String? continuationToken;
  final bool isLoadingMore;
  final bool isLoading;
  final String? error;

  bool get hasMore => continuationToken != null;

  ChannelPlaylistTabData copyWith({
    List<ChannelPlaylistItem>? items,
    String? continuationToken,
    bool clearToken = false,
    bool? isLoadingMore,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return ChannelPlaylistTabData(
      items: items ?? this.items,
      continuationToken: clearToken
          ? null
          : (continuationToken ?? this.continuationToken),
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => [
    items,
    continuationToken,
    isLoadingMore,
    isLoading,
    error,
  ];
}

class ChannelDetailState extends Equatable {
  const ChannelDetailState({
    this.status = ChannelDetailStatus.initial,
    this.channelId = '',
    this.detail,
    this.videos = const ChannelTabData(),
    this.shorts = const ChannelTabData(),
    this.streams = const ChannelTabData(),
    this.playlists = const ChannelPlaylistTabData(),
    this.errorMessage,
    this.isRefreshing = false,
  });

  final ChannelDetailStatus status;
  final String channelId;
  final ChannelDetail? detail;
  final ChannelTabData videos;
  final ChannelTabData shorts;
  final ChannelTabData streams;
  final ChannelPlaylistTabData playlists;
  final String? errorMessage;

  /// True while freshly re-validating content that was rendered from cache
  /// (stale-while-revalidate).
  final bool isRefreshing;

  /// The tab data slice for a video-like tab.
  ChannelTabData tabData(ChannelTab tab) => switch (tab) {
    ChannelTab.videos => videos,
    ChannelTab.shorts => shorts,
    ChannelTab.streams => streams,
    ChannelTab.playlists => const ChannelTabData(),
  };

  /// Returns a copy of the state with an updated slice for [tab].
  ChannelDetailState withTabData(ChannelTab tab, ChannelTabData data) =>
      switch (tab) {
        ChannelTab.videos => copyWith(videos: data),
        ChannelTab.shorts => copyWith(shorts: data),
        ChannelTab.streams => copyWith(streams: data),
        ChannelTab.playlists => this,
      };

  /// Content tabs the channel actually advertises, derived from the parsed
  /// channel home page (falls back to non-empty tab lists when the strip
  /// couldn't be parsed).
  List<ChannelTab> availableTabs() {
    final fromDetail = detail?.availableTabs ?? const <String>[];
    bool has(String key) => fromDetail.contains(key);

    final hasVideos = has('videos') || videos.items.isNotEmpty;
    final hasShorts = has('shorts') || shorts.items.isNotEmpty;
    final hasStreams = has('streams') || streams.items.isNotEmpty;
    final hasPlaylists = has('playlists') || playlists.items.isNotEmpty;

    return [
      if (hasVideos) ChannelTab.videos,
      if (hasShorts) ChannelTab.shorts,
      if (hasStreams) ChannelTab.streams,
      if (hasPlaylists) ChannelTab.playlists,
    ];
  }

  ChannelDetailState copyWith({
    ChannelDetailStatus? status,
    String? channelId,
    ChannelDetail? detail,
    ChannelTabData? videos,
    ChannelTabData? shorts,
    ChannelTabData? streams,
    ChannelPlaylistTabData? playlists,
    String? errorMessage,
    bool? isRefreshing,
  }) {
    return ChannelDetailState(
      status: status ?? this.status,
      channelId: channelId ?? this.channelId,
      detail: detail ?? this.detail,
      videos: videos ?? this.videos,
      shorts: shorts ?? this.shorts,
      streams: streams ?? this.streams,
      playlists: playlists ?? this.playlists,
      errorMessage: errorMessage,
      isRefreshing: isRefreshing ?? this.isRefreshing,
    );
  }

  @override
  List<Object?> get props => [
    status,
    channelId,
    detail,
    videos,
    shorts,
    streams,
    playlists,
    errorMessage,
    isRefreshing,
  ];
}
