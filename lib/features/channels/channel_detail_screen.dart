import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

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
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 400) {
      context.read<ChannelDetailBloc>().add(const ChannelUploadsNextPageRequested());
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ChannelDetailBloc, ChannelDetailState>(
      builder: (context, state) {
        switch (state.status) {
          case ChannelDetailStatus.initial:
          case ChannelDetailStatus.loading:
            return Scaffold(
              appBar: AppBar(title: const Text('Channel')),
              body: const Center(child: CircularProgressIndicator()),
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
            return Scaffold(
              body: NestedScrollView(
                headerSliverBuilder: (context, innerScrolled) => [
                  SliverAppBar(
                    pinned: true,
                    expandedHeight: 220,
                    flexibleSpace: FlexibleSpaceBar(
                      background: detail.bannerUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: detail.bannerUrl,
                              fit: BoxFit.cover,
                              placeholder: (context, url) =>
                                  Container(color: Colors.grey[300]),
                              errorWidget: (context, url, error) =>
                                  Container(color: Colors.grey[300]),
                            )
                          : Container(color: Colors.grey[300]),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipOval(
                                child: CachedNetworkImage(
                                  imageUrl: detail.logoUrl,
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => Container(
                                    width: 72,
                                    height: 72,
                                    color: Colors.grey[300],
                                    child: const Icon(Icons.person, size: 36),
                                  ),
                                  errorWidget: (context, url, error) => Container(
                                    width: 72,
                                    height: 72,
                                    color: Colors.grey[300],
                                    child: const Icon(Icons.person, size: 36),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(detail.title,
                                        style: const TextStyle(
                                            fontSize: 20, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    if (detail.subscriberCount != null)
                                      Text(
                                        '${_formatCount(detail.subscriberCount!)} subscribers',
                                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                                      ),
                                    if (detail.country != null)
                                      Text(detail.country!,
                                          style:
                                              TextStyle(color: Colors.grey[600], fontSize: 13)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              _SubscribeButton(channel: detail),
                            ],
                          ),
                          if (detail.description != null && detail.description!.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              detail.description!,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, height: 1.4),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _SliverTabBarDelegate(
                      TabBar(
                        controller: _tabController,
                        tabs: const [
                          Tab(text: 'Videos'),
                          Tab(text: 'About'),
                        ],
                      ),
                    ),
                  ),
                ],
                body: TabBarView(
                  controller: _tabController,
                  children: [
                    _VideosTab(
                      videos: state.videos,
                      hasMore: state.hasMore,
                      isLoadingMore: state.isLoadingMore,
                      scrollController: _scrollController,
                    ),
                    _AboutTab(detail: detail),
                  ],
                ),
              ),
            );
        }
      },
    );
  }

  String _formatCount(int c) {
    if (c >= 1000000) return '${(c / 1000000).toStringAsFixed(1)}M';
    if (c >= 1000) return '${(c / 1000).toStringAsFixed(1)}K';
    return c.toString();
  }
}

class _VideosTab extends StatelessWidget {
  const _VideosTab({
    required this.videos,
    required this.hasMore,
    required this.isLoadingMore,
    required this.scrollController,
  });
  final List<Video> videos;
  final bool hasMore;
  final bool isLoadingMore;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    if (videos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.video_library_outlined, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 12),
              Text('No videos yet', style: TextStyle(color: Colors.grey[600])),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        final state = context.read<ChannelDetailBloc>().state;
        context
            .read<ChannelDetailBloc>()
            .add(ChannelDetailRefreshRequested(state.channelId));
        // wait a bit for bloc to emit
        await Future.delayed(const Duration(milliseconds: 800));
      },
      child: ListView.separated(
        controller: scrollController,
        itemCount: videos.length + (hasMore ? 1 : 0),
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) {
          if (index >= videos.length) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: isLoadingMore
                    ? const CircularProgressIndicator()
                    : const Text('No more videos'),
              ),
            );
          }
          final v = videos[index];
          return InkWell(
            onTap: () => Navigator.of(context).push(PlayerScreen.route(v.id.value, title: v.title)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 168,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: CachedNetworkImage(
                          imageUrl: v.thumbnails.highResUrl,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(color: Colors.grey[300]),
                          errorWidget: (context, url, error) =>
                              Container(color: Colors.grey[300]),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text('${_fmtViews(v.engagement.viewCount)} • ${_fmtDuration(v.duration)}',
                            style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                        if (v.uploadDate != null)
                          Text(_fmtDate(v.uploadDate!),
                              style: TextStyle(fontSize: 12, color: Colors.grey[600])),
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

  String _fmtViews(int v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M views';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K views';
    return '$v views';
  }

  String _fmtDuration(Duration? d) {
    if (d == null) return '';
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) return '${d.inHours}:$m:$s';
    return '$m:$s';
  }

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';
}

class _AboutTab extends StatelessWidget {
  const _AboutTab({required this.detail});
  final ChannelDetail detail;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (detail.description != null && detail.description!.isNotEmpty) ...[
          const Text('Description', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(detail.description!, style: const TextStyle(fontSize: 13, height: 1.5)),
          const Divider(height: 32),
        ],
        _RowInfo(label: 'Subscribers', value: detail.subscriberCount?.toString() ?? '-'),
        const SizedBox(height: 12),
        _RowInfo(label: 'Total views', value: detail.viewCount?.toString() ?? '-'),
        const SizedBox(height: 12),
        _RowInfo(label: 'Joined', value: detail.joinDate ?? '-'),
        const SizedBox(height: 12),
        _RowInfo(label: 'Country', value: detail.country ?? '-'),
        if (detail.links.isNotEmpty) ...[
          const Divider(height: 32),
          const Text('Links', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          for (final link in detail.links)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.link_rounded),
              title: Text(link.title, style: const TextStyle(fontSize: 13)),
              subtitle: Text(link.url.toString(),
                  style: TextStyle(fontSize: 12, color: Colors.grey[600])),
            ),
        ],
      ],
    );
  }
}

class _RowInfo extends StatelessWidget {
  const _RowInfo({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 110, child: Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 13))),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 64, color: Colors.red[300]),
            const SizedBox(height: 16),
            const Text('Failed to load channel', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(message, style: TextStyle(color: Colors.grey[600], fontSize: 13), textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () =>
                  context.read<ChannelDetailBloc>().add(ChannelDetailRequested(channelId)),
              icon: const Icon(Icons.refresh_rounded),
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
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: Theme.of(context).scaffoldBackgroundColor, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant _SliverTabBarDelegate oldDelegate) => false;
}

class _SubscribeButton extends StatelessWidget {
  const _SubscribeButton({required this.channel});
  final ChannelDetail channel;

  void _toggle(BuildContext context) {
    final bloc = context.read<SavedChannelsBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = bloc.state.isSaved(channel.channelId);

    if (saved) {
      bloc.add(RemoveChannelRequested(channel.channelId));
      messenger.showSnackBar(
        SnackBar(content: Text('Unsubscribed from ${channel.title}')),
      );
    } else {
      bloc.add(SaveChannelRequested(SavedChannel(
        channelId: channel.channelId,
        title: channel.title,
        logoUrl: channel.logoUrl,
        bannerUrl: channel.bannerUrl,
        subscriberCount: channel.subscriberCount,
        savedAt: DateTime.now(),
      )));
      messenger.showSnackBar(
        SnackBar(content: Text('Subscribed to ${channel.title}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SavedChannelsBloc, SavedChannelsState>(
      builder: (context, state) {
        final saved = state.isSaved(channel.channelId);
        return saved
            ? FilledButton.icon(
                onPressed: () => _toggle(context),
                icon: const Icon(Icons.subscriptions_outlined),
                label: const Text('Subscribed'),
                style: FilledButton.styleFrom(
                  foregroundColor: Colors.grey[600],
                  backgroundColor: Colors.grey[200],
                ),
              )
            : FilledButton.icon(
                onPressed: () => _toggle(context),
                icon: const Icon(Icons.subscriptions_rounded),
                label: const Text('Subscribe'),
              );
      },
    );
  }
}
