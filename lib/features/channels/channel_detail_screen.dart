import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injector.dart';
import '../../core/network/response_cache.dart';
import '../../core/widgets/shimmer_loading.dart';
import '../../core/widgets/state_views.dart';
import '../../domain/entities/channel.dart';
import '../../domain/repositories/channel_repository.dart';
import 'bloc/channel_detail_bloc.dart';
import 'bloc/channel_detail_event.dart';
import 'bloc/channel_detail_state.dart';
import 'widgets/channel_about_tab.dart';
import 'widgets/channel_playlists_tab.dart';
import 'widgets/channel_shorts_tab.dart';
import 'widgets/channel_tab_common.dart';
import 'widgets/channel_videos_tab.dart';

class ChannelDetailScreen extends StatelessWidget {
  const ChannelDetailScreen({super.key, required this.channelId});
  final String channelId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ChannelDetailBloc(
        repository: getIt<ChannelRepository>(),
        cache: getIt<ResponseCache>(),
      )..add(ChannelDetailRequested(channelId)),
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

  void _updateTabController(
    ChannelDetailState state, {
    bool deferDispose = false,
  }) {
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
              body: ErrorView(
                message: state.errorMessage ?? 'Failed to load channel',
                onRetry: () => context.read<ChannelDetailBloc>().add(
                  ChannelDetailRequested(widget.channelId),
                ),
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
              ChannelVideosTabView(tab: ChannelTab.videos, data: state.videos),
            );

            // 2. Shorts Tab (if the channel has one)
            if (availableTabs.contains(ChannelTab.shorts)) {
              tabs.add(const Tab(text: 'Shorts'));
              tabViews.add(
                ChannelShortsTabView(tab: ChannelTab.shorts, data: state.shorts),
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
                ChannelVideosTabView(tab: ChannelTab.streams, data: state.streams),
              );
            }

            // 4. Playlists Tab (if the channel has one)
            if (availableTabs.contains(ChannelTab.playlists)) {
              tabs.add(const Tab(text: 'Playlists'));
              tabViews.add(ChannelPlaylistsTabView(data: state.playlists));
            }

            // 5. About Tab
            tabs.add(const Tab(text: 'About'));
            tabViews.add(ChannelAboutTabView(detail: detail));

            return Scaffold(
              body: NestedScrollView(
                headerSliverBuilder: (context, innerScrolled) => [
                  _BannerAppBar(detail: detail),
                  _ChannelHeader(detail: detail),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: SliverTabBarDelegate(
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
                body: TabBarView(controller: _tabController, children: tabViews),
              ),
            );
        }
      },
    );
  }
}

/// Banner + back button.
class _BannerAppBar extends StatelessWidget {
  const _BannerAppBar({required this.detail});

  final ChannelDetail detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SliverAppBar(
      pinned: true,
      expandedHeight: 180,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: CircleAvatar(
          backgroundColor: Colors.black.withValues(alpha: 0.5),
          child: IconButton(
            tooltip: 'Back',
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
                placeholder: (context, url) =>
                    Container(color: scheme.surfaceContainerHighest),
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
            // Gradient scrim for legibility.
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
    );
  }
}

/// Avatar, name, handle, counts, subscribe button and description snippet.
class _ChannelHeader extends StatelessWidget {
  const _ChannelHeader({required this.detail});

  final ChannelDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.surface, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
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
                      errorWidget: (context, url, error) => Container(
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
                          if (detail.subscriberCountLabel.isNotEmpty)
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
                          if (detail.subscriberCountLabel.isNotEmpty &&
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
                ChannelSubscribeButton(
                  channelId: detail.channelId,
                  title: detail.title,
                  logoUrl: detail.logoUrl,
                  bannerUrl: detail.bannerUrl,
                  subscriberCount: detail.subscriberCount,
                ),
              ],
            ),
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
    );
  }
}
