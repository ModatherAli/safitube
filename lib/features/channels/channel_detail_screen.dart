import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/widgets/shimmer_loading.dart';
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
    return MaterialPageRoute(builder: (context) => ChannelDetailScreen(channelId: channelId));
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

class _ChannelDetailViewState extends State<ChannelDetailView> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 400) {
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return BlocBuilder<ChannelDetailBloc, ChannelDetailState>(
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
            return Scaffold(
              body: NestedScrollView(
                headerSliverBuilder: (context, innerScrolled) => [
                  SliverAppBar(
                    pinned: true,
                    expandedHeight: 200,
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
                              errorWidget: (context, url, error) =>
                                  Container(color: scheme.surfaceContainerHighest),
                            )
                          else
                            Container(
                              color: scheme.surfaceContainerHighest,
                              child: Center(
                                child: Icon(
                                  Icons.account_circle_outlined,
                                  size: 64,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          // Subtle gradient scrim for readability
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.5),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.6),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Profile Header Info
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: scheme.surface, width: 3),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.1),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ClipOval(
                                  child: CachedNetworkImage(
                                    imageUrl: detail.logoUrl,
                                    fit: BoxFit.cover,
                                    placeholder: (context, url) => Container(
                                      color: scheme.surfaceContainerHighest,
                                      child: Icon(
                                        Icons.person_rounded,
                                        size: 36,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    errorWidget: (context, url, error) => Container(
                                      color: scheme.surfaceContainerHighest,
                                      child: Icon(
                                        Icons.person_rounded,
                                        size: 36,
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
                                      style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 4),
                                    if (detail.subscriberCount != null)
                                      Text(
                                        '${_formatCount(detail.subscriberCount!)} subscribers',
                                        style: text.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    if (detail.country != null)
                                      Text(
                                        detail.country!,
                                        style: text.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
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
                        indicatorColor: scheme.primary,
                        indicatorWeight: 2.5,
                        labelColor: scheme.primary,
                        unselectedLabelColor: scheme.onSurfaceVariant,
                        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    if (videos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.video_library_outlined, size: 56, color: scheme.onSurfaceVariant),
              const SizedBox(height: 14),
              Text(
                'No videos found',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        final state = context.read<ChannelDetailBloc>().state;
        context.read<ChannelDetailBloc>().add(ChannelDetailRefreshRequested(state.channelId));
        await Future.delayed(const Duration(milliseconds: 600));
      },
      child: ListView.separated(
        controller: scrollController,
        itemCount: videos.length + (hasMore ? 1 : 0),
        separatorBuilder: (context, index) => const Divider(height: 1, indent: 16, endIndent: 16),
        itemBuilder: (context, index) {
          if (index >= videos.length) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: isLoadingMore
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(
                        'End of videos',
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
              ),
            );
          }
          final v = videos[index];
          return InkWell(
            onTap: () => Navigator.of(context).push(PlayerScreen.route(v.id.value, title: v.title)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 148,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: v.thumbnails.highResUrl.isNotEmpty
                                  ? v.thumbnails.highResUrl
                                  : 'https://i.ytimg.com/vi/${v.id.value}/hqdefault.jpg',
                              fit: BoxFit.cover,
                              placeholder: (context, url) =>
                                  Container(color: scheme.surfaceContainerHighest),
                              errorWidget: (context, url, error) => CachedNetworkImage(
                                imageUrl: 'https://i.ytimg.com/vi/${v.id.value}/hqdefault.jpg',
                                fit: BoxFit.cover,
                                placeholder: (context, url) =>
                                    Container(color: scheme.surfaceContainerHighest),
                                errorWidget: (context, url, error) => Container(
                                  color: scheme.surfaceContainerHighest,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    size: 24,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                            if (v.duration != null)
                              Positioned(
                                right: 6,
                                bottom: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.75),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _fmtDuration(v.duration),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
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
                        const SizedBox(height: 4),
                        Text(
                          '${_fmtViews(v.engagement.viewCount)}${v.uploadDate != null ? ' • ${_fmtDate(v.uploadDate!)}' : ''}',
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                          ),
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Description Card
        if (detail.description != null && detail.description!.isNotEmpty) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'About Channel',
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    detail.description!,
                    style: text.bodyMedium?.copyWith(color: scheme.onSurface, height: 1.5),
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
                Text('Stats & Info', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                _RowInfo(
                  icon: Icons.people_outline_rounded,
                  label: 'Subscribers',
                  value: detail.subscriberCount != null ? '${detail.subscriberCount}' : 'Hidden',
                ),
                if (detail.viewCount != null) ...[
                  const Divider(height: 16),
                  _RowInfo(
                    icon: Icons.visibility_outlined,
                    label: 'Total views',
                    value: '${detail.viewCount}',
                  ),
                ],
                if (detail.joinDate != null) ...[
                  const Divider(height: 16),
                  _RowInfo(
                    icon: Icons.calendar_today_outlined,
                    label: 'Joined',
                    value: detail.joinDate!,
                  ),
                ],
                if (detail.country != null) ...[
                  const Divider(height: 16),
                  _RowInfo(icon: Icons.public_outlined, label: 'Country', value: detail.country!),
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
                  Text('Links', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final link in detail.links)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.link_rounded, color: scheme.primary),
                      title: Text(
                        link.title,
                        style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        link.url.toString(),
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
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
  const _RowInfo({required this.icon, required this.label, required this.value});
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
        Text(label, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
        const Spacer(),
        Text(value, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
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
              decoration: BoxDecoration(color: scheme.errorContainer, shape: BoxShape.circle),
              child: Icon(Icons.error_outline_rounded, size: 36, color: scheme.onErrorContainer),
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
              onPressed: () =>
                  context.read<ChannelDetailBloc>().add(ChannelDetailRequested(channelId)),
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
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant, width: 1),
        ),
      ),
      child: tabBar,
    );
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
        SnackBar(
          content: Text('Unsubscribed from ${channel.title}'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      bloc.add(
        SaveChannelRequested(
          SavedChannel(
            channelId: channel.channelId,
            title: channel.title,
            logoUrl: channel.logoUrl,
            bannerUrl: channel.bannerUrl,
            subscriberCount: channel.subscriberCount,
            savedAt: DateTime.now(),
          ),
        ),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text('Subscribed to ${channel.title}'),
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
        final saved = state.isSaved(channel.channelId);
        return SizedBox(
          height: 36,
          child: saved
              ? OutlinedButton(
                  onPressed: () => _toggle(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    side: BorderSide(color: scheme.outlineVariant),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  child: const Text(
                    'Subscribe',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
        );
      },
    );
  }
}
