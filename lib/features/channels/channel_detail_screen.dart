import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/widgets/shimmer_loading.dart';
import '../playlists/playlist_screen.dart';
import '../player/player_screen.dart';
import 'bloc/channel_detail_bloc.dart';
import 'bloc/channel_detail_event.dart';
import 'bloc/channel_detail_state.dart';
import 'bloc/saved_channels_bloc.dart';
import 'bloc/saved_channels_event.dart';
import 'bloc/saved_channels_state.dart';
import 'data/channel_repository.dart';
import 'data/models/channel_detail.dart';
import 'data/models/saved_channel.dart';

class ChannelDetailScreen extends StatelessWidget {
  const ChannelDetailScreen({super.key, required this.channelId});
  final String channelId;

  static Route<void> route(String channelId) {
    return MaterialPageRoute(
      builder: (context) => ChannelDetailScreen(channelId: channelId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          ChannelDetailBloc(repository: YoutubeExplodeChannelRepository())
            ..add(ChannelDetailRequested(channelId)),
      child: ChannelDetailView(channelId: channelId),
    );
  }
}

class ChannelDetailView extends StatefulWidget {
  const ChannelDetailView({super.key, required this.channelId});
  final String channelId;

  @override
  State<ChannelDetailView> createState() => _ChannelDetailViewState();
}

class _ChannelDetailViewState extends State<ChannelDetailView>
    with TickerProviderStateMixin {
  TabController? _tabController;
  int _tabCount = 0;

  void _updateTabController(ChannelDetailState state, {bool deferDispose = false}) {
    // Content tabs the channel actually advertises + About.
    final count = state.availableTabs().length + 1;
    if (_tabController == null || _tabCount != count) {
      final old = _tabController;
      _tabCount = count;
      _tabController = TabController(length: count, vsync: this);
      if (old == null) return;
      if (deferDispose) {
        // Called from build: disposing a controller the previous frame's
        // TabBar/TabBarView still reference would throw. Defer one frame.
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      } else {
        old.dispose();
      }
    }
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return BlocConsumer<ChannelDetailBloc, ChannelDetailState>(
      listener: (context, state) {
        if (state.status == ChannelDetailStatus.success) {
          _updateTabController(state);
        }
      },
      builder: (context, state) {
        switch (state.status) {
          case ChannelDetailStatus.initial:
          case ChannelDetailStatus.loading:
            return Scaffold(
              appBar: AppBar(title: const Text('Channel')),
              body: ListView.builder(
                itemCount: 6,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, index) => const VideoTileSkeleton(),
              ),
            );
          case ChannelDetailStatus.failure:
            return Scaffold(
              appBar: AppBar(title: const Text('Channel')),
              body: _ErrorView(
                channelId: widget.channelId,
                message: state.errorMessage ?? 'Failed to load channel',
              ),
            );
          case ChannelDetailStatus.success:
            final detail = state.detail!;
            _updateTabController(state, deferDispose: true);

            // Construct tabs dynamically based on the content tabs the
            // channel actually advertises (Videos / Shorts / Live / Playlists).
            final tabs = <Tab>[];
            final tabViews = <Widget>[];
            final availableTabs = state.availableTabs();

            // 1. Videos Tab
            tabs.add(const Tab(text: 'Videos'));
            tabViews.add(
              _VideosTabView(tab: ChannelTab.videos, data: state.videos),
            );

            // 2. Shorts Tab (if the channel has one)
            if (availableTabs.contains(ChannelTab.shorts)) {
              tabs.add(const Tab(text: 'Shorts'));
              tabViews.add(
                _ShortsTabView(tab: ChannelTab.shorts, data: state.shorts),
              );
            }

            // 3. Live Tab (if the channel has one)
            if (availableTabs.contains(ChannelTab.streams)) {
              final liveCount = state.streams.items
                  .where((s) => s.isLive)
                  .length;
              tabs.add(
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (liveCount > 0) ...[
                        Icon(Icons.circle, size: 7, color: scheme.error),
                        const SizedBox(width: 5),
                      ],
                      const Text('Live'),
                    ],
                  ),
                ),
              );
              tabViews.add(
                _VideosTabView(tab: ChannelTab.streams, data: state.streams),
              );
            }

            // 4. Playlists Tab (if the channel has one)
            if (availableTabs.contains(ChannelTab.playlists)) {
              tabs.add(const Tab(text: 'Playlists'));
              tabViews.add(_PlaylistsTabView(data: state.playlists));
            }

            // 5. About Tab
            tabs.add(const Tab(text: 'About'));
            tabViews.add(_AboutTabView(detail: detail));

            return Scaffold(
              body: NestedScrollView(
                headerSliverBuilder: (context, innerScrolled) => [
                  // Banner Header
                  SliverAppBar(
                    pinned: true,
                    expandedHeight: 180,
                    leading: Padding(
                      padding: const EdgeInsets.all(8),
                      child: CircleAvatar(
                        backgroundColor: Colors.black.withValues(alpha: 0.5),
                        child: IconButton(
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (detail.bannerUrl.isNotEmpty)
                            CachedNetworkImage(
                              imageUrl: detail.bannerUrl,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: scheme.surfaceContainerHighest,
                              ),
                              errorWidget: (context, url, error) => Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      scheme.primary.withValues(alpha: 0.3),
                                      scheme.surfaceContainerHighest,
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    scheme.primary.withValues(alpha: 0.35),
                                    scheme.surfaceContainerHighest,
                                    scheme.secondary.withValues(alpha: 0.2),
                                  ],
                                ),
                              ),
                            ),
                          // Gradient overlay
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.3),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.65),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Channel Header Info
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Avatar
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: scheme.surface,
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.12,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ClipOval(
                                  child: CachedNetworkImage(
                                    imageUrl: detail.logoUrl.isNotEmpty
                                        ? detail.logoUrl
                                        : 'https://i.ytimg.com/vi/default/hqdefault.jpg',
                                    fit: BoxFit.cover,
                                    placeholder: (context, url) => Container(
                                      color: scheme.surfaceContainerHighest,
                                      child: Icon(
                                        Icons.person_rounded,
                                        size: 34,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    errorWidget: (context, url, error) =>
                                        Container(
                                          color: scheme.surfaceContainerHighest,
                                          child: Icon(
                                            Icons.person_rounded,
                                            size: 34,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),

                              // Name & Handle
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      detail.title,
                                      style: text.titleLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 19,
                                        height: 1.25,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    if (detail.handle.isNotEmpty)
                                      Text(
                                        detail.handle,
                                        style: text.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: scheme.primary,
                                        ),
                                      ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        if (detail
                                            .subscriberCountLabel
                                            .isNotEmpty)
                                          Flexible(
                                            child: Text(
                                              detail.subscriberCountLabel,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: text.bodySmall?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                        if (detail
                                                .subscriberCountLabel
                                                .isNotEmpty &&
                                            detail.videoCountLabel.isNotEmpty)
                                          const Text(' • '),
                                        if (detail.videoCountLabel.isNotEmpty)
                                          Flexible(
                                            child: Text(
                                              detail.videoCountLabel,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: text.bodySmall?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(width: 8),
                              _SubscribeButton(detail: detail),
                            ],
                          ),

                          // Bio / Description snippet
                          if (detail.description.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              detail.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // Tab Bar Header
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _SliverTabBarDelegate(
                      TabBar(
                        controller: _tabController,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        indicatorColor: scheme.primary,
                        indicatorWeight: 2.5,
                        labelColor: scheme.primary,
                        unselectedLabelColor: scheme.onSurfaceVariant,
                        labelStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                        unselectedLabelStyle: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 13.5,
                        ),
                        tabs: tabs,
                      ),
                    ),
                  ),
                ],
                body: TabBarView(
                  controller: _tabController,
                  children: tabViews,
                ),
              ),
            );
        }
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Videos & Streams Tab
// ─────────────────────────────────────────────────────────────────────────────
class _VideosTabView extends StatefulWidget {
  const _VideosTabView({required this.tab, required this.data});
  final ChannelTab tab;
  final ChannelTabData data;

  @override
  State<_VideosTabView> createState() => _VideosTabViewState();
}

class _VideosTabViewState extends State<_VideosTabView> {
  late final ScrollController _scroll = ScrollController()
    ..addListener(_onScroll);

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) {
      context.read<ChannelDetailBloc>().add(
        ChannelTabNextPageRequested(widget.tab),
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final data = widget.data;
    final videos = data.items;

    return Column(
      children: [
        _TabFilterBar(
          selected: data.selectedSort,
          onSelected: (sort) => context.read<ChannelDetailBloc>().add(
            ChannelTabSortChanged(widget.tab, sort),
          ),
        ),
        Expanded(
          child: data.isLoading
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
              : videos.isEmpty
              ? _EmptyTab(
                  icon: Icons.video_library_outlined,
                  message: 'No content found',
                )
              : RefreshIndicator(
                  onRefresh: () async {
                    final state = context.read<ChannelDetailBloc>().state;
                    context.read<ChannelDetailBloc>().add(
                      ChannelDetailRefreshRequested(state.channelId),
                    );
                    await Future.delayed(const Duration(milliseconds: 600));
                  },
                  child: ListView.separated(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: videos.length + 1,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    itemBuilder: (context, index) {
                      if (index >= videos.length) {
                        return _TabFooter(isLoadingMore: data.isLoadingMore);
                      }
                      final v = videos[index];
                      return InkWell(
                        onTap: () => Navigator.of(
                          context,
                        ).push(PlayerScreen.route(v.videoId, title: v.title)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Thumbnail
                              SizedBox(
                                width: 144,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: AspectRatio(
                                    aspectRatio: 16 / 9,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        CachedNetworkImage(
                                          imageUrl: v.thumbnailUrl.isNotEmpty
                                              ? v.thumbnailUrl
                                              : 'https://i.ytimg.com/vi/${v.videoId}/hqdefault.jpg',
                                          fit: BoxFit.cover,
                                          placeholder: (context, url) =>
                                              Container(
                                                color: scheme
                                                    .surfaceContainerHighest,
                                              ),
                                          errorWidget: (context, url, error) =>
                                              CachedNetworkImage(
                                                imageUrl:
                                                    'https://i.ytimg.com/vi/${v.videoId}/hqdefault.jpg',
                                                fit: BoxFit.cover,
                                                placeholder: (context, url) =>
                                                    Container(
                                                      color: scheme
                                                          .surfaceContainerHighest,
                                                    ),
                                                errorWidget:
                                                    (
                                                      context,
                                                      url,
                                                      error,
                                                    ) => Container(
                                                      color: scheme
                                                          .surfaceContainerHighest,
                                                      child: Icon(
                                                        Icons
                                                            .broken_image_outlined,
                                                        size: 24,
                                                        color: scheme
                                                            .onSurfaceVariant,
                                                      ),
                                                    ),
                                              ),
                                        ),
                                        if (v.durationLabel.isNotEmpty)
                                          Positioned(
                                            right: 6,
                                            bottom: 6,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.black.withValues(
                                                  alpha: 0.75,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                v.durationLabel,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (v.isLive)
                                          Positioned(
                                            left: 6,
                                            bottom: 6,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: scheme.error,
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                              child: const Text(
                                                'LIVE',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),

                              // Metadata
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      v.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        height: 1.3,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Row(
                                      children: [
                                        if (v.viewCountLabel.isNotEmpty)
                                          Text(
                                            v.viewCountLabel,
                                            style: text.bodySmall?.copyWith(
                                              color: scheme.onSurfaceVariant
                                                  .withValues(alpha: 0.8),
                                            ),
                                          ),
                                        if (v.viewCountLabel.isNotEmpty &&
                                            v.uploadDateLabel.isNotEmpty)
                                          const Text(' • '),
                                        if (v.uploadDateLabel.isNotEmpty)
                                          Expanded(
                                            child: Text(
                                              v.uploadDateLabel,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: text.bodySmall?.copyWith(
                                                color: scheme.onSurfaceVariant
                                                    .withValues(alpha: 0.8),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared tab helpers
// ─────────────────────────────────────────────────────────────────────────────

/// Dispatches a full channel reload and resolves when the bloc reaches
/// success again (bounded so the spinner never hangs forever).
Future<void> _refreshChannel(BuildContext context) async {
  final bloc = context.read<ChannelDetailBloc>();
  final channelId = bloc.state.channelId;
  if (channelId.isEmpty) return;
  bloc.add(ChannelDetailRefreshRequested(channelId));
  await bloc.stream
      .firstWhere((s) => s.status == ChannelDetailStatus.success)
      .timeout(const Duration(seconds: 10), onTimeout: () => bloc.state);
}

// ─────────────────────────────────────────────────────────────────────────────
// Shorts Tab (Vertical Grid)
// ─────────────────────────────────────────────────────────────────────────────
class _ShortsTabView extends StatefulWidget {
  const _ShortsTabView({required this.tab, required this.data});
  final ChannelTab tab;
  final ChannelTabData data;

  @override
  State<_ShortsTabView> createState() => _ShortsTabViewState();
}

class _ShortsTabViewState extends State<_ShortsTabView> {
  late final ScrollController _scroll = ScrollController()
    ..addListener(_onScroll);

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) {
      context.read<ChannelDetailBloc>().add(
        ChannelTabNextPageRequested(widget.tab),
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = widget.data;
    final shorts = data.items;

    if (shorts.isEmpty && data.isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (shorts.isEmpty) {
      return const _EmptyTab(
        icon: Icons.movie_outlined,
        message: 'No shorts found',
      );
    }

    return RefreshIndicator.adaptive(
      onRefresh: () => _refreshChannel(context),
      child: GridView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        controller: _scroll,
        padding: const EdgeInsets.only(
          left: 12,
          right: 12,
          top: 12,
          bottom: 16,
        ),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 150,
          childAspectRatio: 9 / 16,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        itemCount: shorts.length + 1,
        itemBuilder: (context, index) {
          if (index >= shorts.length) {
            return _TabFooter(isLoadingMore: data.isLoadingMore);
          }
          final item = shorts[index];
          return InkWell(
            onTap: () => Navigator.of(
              context,
            ).push(PlayerScreen.route(item.videoId, title: item.title)),
            borderRadius: BorderRadius.circular(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: item.thumbnailUrl.isNotEmpty
                        ? item.thumbnailUrl
                        : 'https://i.ytimg.com/vi/${item.videoId}/hqdefault.jpg',
                    fit: BoxFit.cover,
                    placeholder: (context, url) =>
                        Container(color: scheme.surfaceContainerHighest),
                    errorWidget: (context, url, error) =>
                        Container(color: scheme.surfaceContainerHighest),
                  ),
                  // Gradient scrim
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        if (item.viewCountLabel.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            item.viewCountLabel,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Playlists Tab
// ─────────────────────────────────────────────────────────────────────────────
class _PlaylistsTabView extends StatefulWidget {
  const _PlaylistsTabView({required this.data});
  final ChannelPlaylistTabData data;

  @override
  State<_PlaylistsTabView> createState() => _PlaylistsTabViewState();
}

class _PlaylistsTabViewState extends State<_PlaylistsTabView> {
  late final ScrollController _scroll = ScrollController()
    ..addListener(_onScroll);

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) {
      context.read<ChannelDetailBloc>().add(
        const ChannelTabNextPageRequested(ChannelTab.playlists),
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final data = widget.data;
    final playlists = data.items;

    if (playlists.isEmpty && data.isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (playlists.isEmpty) {
      return const _EmptyTab(
        icon: Icons.playlist_play_rounded,
        message: 'No playlists found',
      );
    }

    return RefreshIndicator.adaptive(
      onRefresh: () => _refreshChannel(context),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        itemCount: playlists.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index >= playlists.length) {
            return _TabFooter(isLoadingMore: data.isLoadingMore);
          }
          final pl = playlists[index];
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.of(
                context,
              ).push(PlaylistScreen.route(pl.playlistId)),
              child: Row(
                children: [
                  SizedBox(
                    width: 130,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (pl.thumbnailUrl.isNotEmpty)
                            CachedNetworkImage(
                              imageUrl: pl.thumbnailUrl,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: scheme.surfaceContainerHighest,
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: scheme.surfaceContainerHighest,
                              ),
                            )
                          else
                            Container(color: scheme.surfaceContainerHighest),
                          Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            width: 42,
                            child: Container(
                              color: Colors.black.withValues(alpha: 0.65),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.playlist_play_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  if (pl.videoCountLabel.isNotEmpty)
                                    Text(
                                      pl.videoCountLabel,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 6,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pl.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Playlist',
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Tab filter bar (Latest / Popular / Oldest — like YouTube's chips)
// ─────────────────────────────────────────────────────────────────────────────
class _TabFilterBar extends StatelessWidget {
  const _TabFilterBar({required this.selected, required this.onSelected});
  final ChannelSortOption? selected;
  final ValueChanged<ChannelSortOption> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget chip(String label, ChannelSortOption option) {
      final isSelected = (selected ?? ChannelSortOption.latest) == option;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(
          label: Text(label),
          selected: isSelected,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          labelStyle: TextStyle(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
          selectedColor: scheme.primaryContainer,
          onSelected: (_) => onSelected(option),
        ),
      );
    }

    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          chip('Latest', ChannelSortOption.latest),
          chip('Popular', ChannelSortOption.popular),
          chip('Oldest', ChannelSortOption.oldest),
        ],
      ),
    );
  }
}

/// Spinner footer shown while the next page loads.
class _TabFooter extends StatelessWidget {
  const _TabFooter({required this.isLoadingMore});
  final bool isLoadingMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: isLoadingMore
            ? const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const SizedBox(height: 26),
      ),
    );
  }
}

/// Empty state used across channel content tabs.
class _EmptyTab extends StatelessWidget {
  const _EmptyTab({required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 54, color: scheme.onSurfaceVariant),
            const SizedBox(height: 14),
            Text(
              message,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// About Tab
// ─────────────────────────────────────────────────────────────────────────────
class _AboutTabView extends StatelessWidget {
  const _AboutTabView({required this.detail});
  final ChannelDetail detail;

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Description Card
        if (detail.description.isNotEmpty) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'About Channel',
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    detail.description,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Channel Stats Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stats & Info',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (detail.subscriberCountLabel.isNotEmpty)
                  _RowInfo(
                    icon: Icons.people_outline_rounded,
                    label: 'Subscribers',
                    value: detail.subscriberCountLabel,
                  ),
                if (detail.videoCountLabel.isNotEmpty) ...[
                  const Divider(height: 16),
                  _RowInfo(
                    icon: Icons.video_library_outlined,
                    label: 'Videos',
                    value: detail.videoCountLabel,
                  ),
                ],
                if (detail.handle.isNotEmpty) ...[
                  const Divider(height: 16),
                  _RowInfo(
                    icon: Icons.alternate_email_rounded,
                    label: 'Handle',
                    value: detail.handle,
                  ),
                ],
                if (detail.country != null && detail.country!.isNotEmpty) ...[
                  const Divider(height: 16),
                  _RowInfo(
                    icon: Icons.public_outlined,
                    label: 'Country',
                    value: detail.country!,
                  ),
                ],
              ],
            ),
          ),
        ),

        // Links Card
        if (detail.links.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Links',
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final link in detail.links)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.link_rounded, color: scheme.primary),
                      title: Text(
                        link.title,
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        link.url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      onTap: () => _openUrl(link.url),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RowInfo extends StatelessWidget {
  const _RowInfo({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Text(
          label,
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const Spacer(),
        Text(
          value,
          style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.channelId, required this.message});
  final String channelId;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 36,
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Failed to load channel',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => context.read<ChannelDetailBloc>().add(
                ChannelDetailRequested(channelId),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverTabBarDelegate(this.tabBar);
  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
            width: 1,
          ),
        ),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _SliverTabBarDelegate oldDelegate) => true;
}

class _SubscribeButton extends StatelessWidget {
  const _SubscribeButton({required this.detail});
  final ChannelDetail detail;

  void _toggle(BuildContext context) {
    final bloc = context.read<SavedChannelsBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = bloc.state.isSaved(detail.channelId);

    if (saved) {
      bloc.add(RemoveChannelRequested(detail.channelId));
      messenger.showSnackBar(
        SnackBar(
          content: Text('Unsubscribed from ${detail.title}'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      bloc.add(
        SaveChannelRequested(
          SavedChannel(
            channelId: detail.channelId,
            title: detail.title,
            logoUrl: detail.logoUrl,
            bannerUrl: detail.bannerUrl,
            subscriberCount: detail.subscriberCount,
            savedAt: DateTime.now(),
          ),
        ),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text('Subscribed to ${detail.title}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return BlocBuilder<SavedChannelsBloc, SavedChannelsState>(
      builder: (context, state) {
        final saved = state.isSaved(detail.channelId);
        return SizedBox(
          height: 40,
          child: saved
              ? OutlinedButton(
                  onPressed: () => _toggle(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    side: BorderSide(color: scheme.outlineVariant),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    'Subscribed',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              : FilledButton(
                  onPressed: () => _toggle(context),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Text(
                    'Subscribe',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
        );
      },
    );
  }
}
