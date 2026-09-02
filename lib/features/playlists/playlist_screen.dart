import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/widgets/shimmer_loading.dart';
import '../player/player_screen.dart';
import 'bloc/playlist_bloc.dart';
import 'bloc/playlist_event.dart';
import 'bloc/playlist_state.dart';
import 'data/models/playlist_detail.dart';
import 'data/playlist_repository.dart';

class PlaylistScreen extends StatelessWidget {
  const PlaylistScreen({super.key, required this.playlistId});
  final String playlistId;

  static Route<void> route(String playlistId) {
    return MaterialPageRoute(
      builder: (context) => PlaylistScreen(playlistId: playlistId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          PlaylistBloc(repository: YoutubeExplodePlaylistRepository())
            ..add(PlaylistRequested(playlistId)),
      child: const PlaylistView(),
    );
  }
}

class PlaylistView extends StatelessWidget {
  const PlaylistView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: BlocBuilder<PlaylistBloc, PlaylistState>(
          builder: (context, state) {
            final title = state.detail?.title ?? 'Playlist';
            return Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            );
          },
        ),
      ),
      body: BlocBuilder<PlaylistBloc, PlaylistState>(
        builder: (context, state) {
          switch (state.status) {
            case PlaylistStatus.initial:
            case PlaylistStatus.loading:
              return const _PlaylistSkeleton();
            case PlaylistStatus.failure:
              return _ErrorView(
                message: state.errorMessage ?? 'Unknown error',
                onRetry: () => context.read<PlaylistBloc>().add(
                  PlaylistRetryRequested(state.playlistId),
                ),
              );
            case PlaylistStatus.success:
              final detail = state.detail;
              if (detail == null || state.videos.isEmpty) {
                return _EmptyView(title: detail?.title ?? 'Playlist');
              }
              return _PlaylistContent(
                detail: detail,
                videos: state.videos,
                isLoadingMore: state.isLoadingMore,
              );
          }
        },
      ),
    );
  }
}

class _PlaylistContent extends StatefulWidget {
  const _PlaylistContent({
    required this.detail,
    required this.videos,
    required this.isLoadingMore,
  });
  final PlaylistDetail detail;
  final List<PlaylistVideoItem> videos;
  final bool isLoadingMore;

  @override
  State<_PlaylistContent> createState() => _PlaylistContentState();
}

class _PlaylistContentState extends State<_PlaylistContent> {
  late final ScrollController _scroll = ScrollController()
    ..addListener(_onScroll);

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) {
      context.read<PlaylistBloc>().add(const PlaylistNextPageRequested());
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
    final detail = widget.detail;
    final videos = widget.videos;

    return RefreshIndicator.adaptive(
      onRefresh: () async {
        final bloc = context.read<PlaylistBloc>();
        bloc.add(PlaylistRetryRequested(widget.detail.playlistId));
        await bloc.stream
            .firstWhere((s) => s.status == PlaylistStatus.success)
            .timeout(const Duration(seconds: 10), onTimeout: () => bloc.state);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        controller: _scroll,
        slivers: [
          SliverToBoxAdapter(child: _PlaylistHeader(detail: detail)),
          SliverList.separated(
            itemCount: videos.length + 1,
            separatorBuilder: (context, index) =>
                const Divider(height: 1, indent: 16, endIndent: 16),
            itemBuilder: (context, index) {
              // Footer: spinner while the next page loads.
              if (index >= videos.length) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: widget.isLoadingMore || detail.hasMore
                        ? const SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const SizedBox(height: 26),
                  ),
                );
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
                      // Position / index badge
                      SizedBox(
                        width: 24,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 30),
                          child: Text(
                            '${index + 1}',
                            textAlign: TextAlign.center,
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Thumbnail
                      Expanded(
                        child: Row(
                          children: [
                            SizedBox(
                              width: 130,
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
                                            Container(
                                              color: scheme
                                                  .surfaceContainerHighest,
                                              child: Icon(
                                                Icons.broken_image_outlined,
                                                size: 24,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                      ),
                                      if (v.durationLabel.isNotEmpty)
                                        Positioned(
                                          right: 6,
                                          bottom: 6,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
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
                                    v.author,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant.withValues(
                                        alpha: 0.8,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _subtitle(v),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant.withValues(
                                        alpha: 0.8,
                                      ),
                                    ),
                                  ),
                                ],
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
        ],
      ),
    );
  }

  String _subtitle(PlaylistVideoItem v) {
    final parts = <String>[];
    if (v.viewCountLabel.isNotEmpty) parts.add(v.viewCountLabel);
    if (v.uploadDateLabel.isNotEmpty) parts.add(v.uploadDateLabel);
    return parts.join(' • ');
  }
}

class _PlaylistHeader extends StatelessWidget {
  const _PlaylistHeader({required this.detail});
  final PlaylistDetail detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: detail.thumbnailUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: detail.thumbnailUrl,
                        fit: BoxFit.cover,
                        placeholder: (context, url) =>
                            Container(color: scheme.surfaceContainerHighest),
                        errorWidget: (context, url, error) =>
                            Container(color: scheme.surfaceContainerHighest),
                      )
                    : Container(
                        color: scheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.playlist_play_rounded,
                          size: 32,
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
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                if (detail.author.isNotEmpty)
                  Text(
                    detail.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                if (detail.videoCountLabel.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail.videoCountLabel,
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    _StatChip(
                      icon: Icons.playlist_play_rounded,
                      label: '${detail.videos.length} videos',
                    ),
                    if (detail.videos.isNotEmpty)
                      _StatChip(
                        icon: Icons.schedule_rounded,
                        label: _totalDuration(detail.videos),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _totalDuration(List<PlaylistVideoItem> videos) {
    var total = Duration.zero;
    for (final v in videos) {
      final parts = v.durationLabel.split(':');
      if (parts.length == 3) {
        total += Duration(
          hours: int.tryParse(parts[0]) ?? 0,
          minutes: int.tryParse(parts[1]) ?? 0,
          seconds: int.tryParse(parts[2]) ?? 0,
        );
      } else if (parts.length == 2) {
        total += Duration(
          minutes: int.tryParse(parts[0]) ?? 0,
          seconds: int.tryParse(parts[1]) ?? 0,
        );
      }
    }
    final h = total.inHours;
    final m = total.inMinutes % 60;
    if (h > 0) return '${h}h ${m}m';
    return '${total.inMinutes}m';
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: scheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaylistSkeleton extends StatelessWidget {
  const _PlaylistSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        const ShimmerLoading(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(width: 140, height: 79, borderRadius: 14),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(
                        height: 16,
                        width: double.infinity,
                        borderRadius: 4,
                      ),
                      SizedBox(height: 10),
                      ShimmerBox(height: 12, width: 120, borderRadius: 4),
                      SizedBox(height: 10),
                      ShimmerBox(height: 12, width: 160, borderRadius: 4),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        for (var i = 0; i < 6; i++)
          const ShimmerLoading(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBox(width: 24, height: 60, borderRadius: 4),
                  SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        ShimmerBox(width: 130, height: 73, borderRadius: 12),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ShimmerBox(
                                height: 14,
                                width: double.infinity,
                                borderRadius: 4,
                              ),
                              SizedBox(height: 8),
                              ShimmerBox(
                                height: 11,
                                width: 100,
                                borderRadius: 4,
                              ),
                              SizedBox(height: 6),
                              ShimmerBox(
                                height: 11,
                                width: 70,
                                borderRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.title});
  final String title;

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
            Icon(
              Icons.playlist_play_rounded,
              size: 54,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 14),
            Text(
              'No videos in this playlist',
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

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
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 38,
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Something went wrong',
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
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
