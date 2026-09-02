import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/widgets/shimmer_loading.dart';
import '../channels/bloc/saved_channels_bloc.dart';
import '../channels/bloc/saved_channels_event.dart';
import '../channels/bloc/saved_channels_state.dart';
import '../channels/channel_detail_screen.dart';
import '../channels/data/models/saved_channel.dart';
import '../downloads/bloc/downloads_bloc.dart';
import '../downloads/bloc/downloads_state.dart';
import '../downloads/data/models/download_item.dart';
import '../downloads/downloads_screen.dart';
import '../downloads/widgets/download_sheet.dart';
import 'bloc/player_bloc.dart';
import 'bloc/player_event.dart';
import 'bloc/player_state.dart';
import 'data/models/video_detail.dart';
import 'data/video_repository.dart';
import 'widgets/video_player_widget.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key, required this.videoId, this.initialTitle});
  final String videoId;
  final String? initialTitle;

  static Route<void> route(String videoId, {String? title}) {
    return MaterialPageRoute(
      builder: (context) => PlayerScreen(videoId: videoId, initialTitle: title),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          PlayerBloc(repository: YoutubeExplodeVideoRepository())..add(PlayerRequested(videoId)),
      child: PlayerView(videoId: videoId, initialTitle: initialTitle),
    );
  }
}

class PlayerView extends StatefulWidget {
  const PlayerView({super.key, required this.videoId, this.initialTitle});
  final String videoId;
  final String? initialTitle;

  @override
  State<PlayerView> createState() => _PlayerViewState();
}

class _PlayerViewState extends State<PlayerView> with WidgetsBindingObserver {
  bool _expanded = false;

  /// Handle to the inline player so it can be paused when the app is
  /// backgrounded or when a related video is opened on top.
  final GlobalKey<VideoPlayerWidgetState> _playerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _playerKey.currentState?.pause();
    }
  }

  void _copyLink(String videoId) {
    Clipboard.setData(ClipboardData(text: 'https://www.youtube.com/watch?v=$videoId'));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Video link copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Scaffold(
      appBar: AppBar(
        title: BlocBuilder<PlayerBloc, PlayerState>(
          builder: (context, state) {
            final title = state.detail?.title ?? widget.initialTitle ?? 'Playing Video';
            return Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            );
          },
        ),
        actions: [
          IconButton(
            tooltip: 'Copy video link',
            icon: const Icon(Icons.link_rounded),
            onPressed: () => _copyLink(widget.videoId),
          ),
        ],
      ),
      body: BlocBuilder<PlayerBloc, PlayerState>(
        builder: (context, state) {
          switch (state.status) {
            case PlayerStatus.initial:
            case PlayerStatus.loading:
              return Column(
                children: [
                  const AspectRatio(aspectRatio: 16 / 9, child: ShimmerBox(borderRadius: 0)),
                  Expanded(
                    child: ListView.builder(
                      itemCount: 4,
                      physics: const NeverScrollableScrollPhysics(),
                      itemBuilder: (context, index) => const VideoTileSkeleton(),
                    ),
                  ),
                ],
              );
            case PlayerStatus.failure:
              return _ErrorView(
                videoId: widget.videoId,
                message: state.errorMessage ?? 'Failed to load video',
              );
            case PlayerStatus.success:
              final detail = state.detail!;
              return CustomScrollView(
                slivers: [
                  // Video Player
                  SliverToBoxAdapter(
                    child: Container(
                      color: Colors.black,
                      child: VideoPlayerWidget(
                        key: _playerKey,
                        streamUrl: state.streamUrl!,
                        formats: detail.availableFormats,
                      ),
                    ),
                  ),

                  // Metadata and actions
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title
                          Text(
                            detail.title,
                            style: text.titleMedium?.copyWith(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Views and date row
                          Row(
                            children: [
                              Text(
                                _formatViews(detail.viewCount),
                                style: text.bodySmall?.copyWith(fontWeight: FontWeight.w500),
                              ),
                              if (detail.uploadDate != null) ...[
                                const Text(' • '),
                                Text(_formatDate(detail.uploadDate!), style: text.bodySmall),
                              ],
                              if (detail.isLive) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: scheme.error,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'LIVE',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Actions Row (Download, Share)
                          Row(
                            children: [
                              _PlayerDownloadButton(detail: detail),
                              const SizedBox(width: 10),
                              _PlayerShareButton(videoId: widget.videoId, title: detail.title),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Channel Row & Subscribe
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                InkWell(
                                  onTap: () => Navigator.of(
                                    context,
                                  ).push(ChannelDetailScreen.route(detail.channelId)),
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: scheme.primaryContainer,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text(
                                        detail.channelTitle.isNotEmpty
                                            ? detail.channelTitle[0].toUpperCase()
                                            : '?',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                          color: scheme.onPrimaryContainer,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => Navigator.of(
                                      context,
                                    ).push(ChannelDetailScreen.route(detail.channelId)),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          detail.channelTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          'Channel',
                                          style: text.bodySmall?.copyWith(
                                            fontSize: 11,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                _PlayerSubscribeButton(detail: detail),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Expandable Description
                          if (detail.description.isNotEmpty)
                            Material(
                              color: scheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                onTap: () => setState(() => _expanded = !_expanded),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: scheme.outlineVariant, width: 1),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        detail.description,
                                        maxLines: _expanded ? null : 2,
                                        overflow: _expanded ? null : TextOverflow.ellipsis,
                                        style: text.bodyMedium?.copyWith(
                                          color: scheme.onSurface,
                                          height: 1.45,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _expanded ? 'Show less' : 'Show more',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: scheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),

                          // Related Videos Header
                          if (state.related.isNotEmpty) ...[
                            Row(
                              children: [
                                Text(
                                  'Related Videos',
                                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const Spacer(),
                                Text('${state.related.length} videos', style: text.bodySmall),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // Related Videos List
                  if (state.related.isNotEmpty)
                    SliverList.separated(
                      itemCount: state.related.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1, indent: 16, endIndent: 16),
                      itemBuilder: (context, index) {
                        final v = state.related[index];
                        return _RelatedTile(video: v, playerKey: _playerKey);
                      },
                    )
                  else
                    const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              );
          }
        },
      ),
    );
  }

  String _formatViews(int v) {
    // Strip a trailing ".0" so "7.0M" renders as "7M".
    String compact(double n, String suffix) {
      var s = n.toStringAsFixed(1);
      if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
      return '$s$suffix views';
    }

    if (v >= 1000000) return compact(v / 1000000, 'M');
    if (v >= 1000) return compact(v / 1000, 'K');
    return '$v views';
  }

  String _formatDate(DateTime d) => '${d.day}/${d.month}/${d.year}';
}

class _PlayerSubscribeButton extends StatelessWidget {
  const _PlayerSubscribeButton({required this.detail});
  final dynamic detail;

  void _toggle(BuildContext context) {
    final bloc = context.read<SavedChannelsBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final isSaved = bloc.state.isSaved(detail.channelId as String);

    if (isSaved) {
      bloc.add(RemoveChannelRequested(detail.channelId as String));
      messenger.showSnackBar(
        SnackBar(
          content: Text('Unsubscribed from ${detail.channelTitle}'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      bloc.add(
        SaveChannelRequested(
          SavedChannel(
            channelId: detail.channelId as String,
            title: detail.channelTitle as String,
            logoUrl: '',
            bannerUrl: '',
            subscriberCount: null,
            savedAt: DateTime.now(),
          ),
        ),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text('Subscribed to ${detail.channelTitle}'),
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
        final isSaved = state.isSaved(detail.channelId as String);
        return SizedBox(
          height: 40,
          child: isSaved
              ? OutlinedButton(
                  onPressed: () => _toggle(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    side: BorderSide(color: scheme.outlineVariant),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                  ),
                  child: Text(
                    'Subscribed',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              : FilledButton(
                  onPressed: () => _toggle(context),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                  ),
                  child: const Text(
                    'Subscribe',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
        );
      },
    );
  }
}

class _RelatedTile extends StatelessWidget {
  const _RelatedTile({required this.video, required this.playerKey});
  final Video video;
  final GlobalKey<VideoPlayerWidgetState> playerKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final thumb = video.thumbnails.highResUrl;

    return InkWell(
      onTap: () {
        // Stop the outgoing player before covering it with the new one,
        // otherwise both keep playing audio simultaneously.
        playerKey.currentState?.pause();
        Navigator.of(context).push(PlayerScreen.route(video.id.value, title: video.title));
      },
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
                        imageUrl: thumb.isNotEmpty
                            ? thumb
                            : 'https://i.ytimg.com/vi/${video.id.value}/hqdefault.jpg',
                        fit: BoxFit.cover,
                        placeholder: (context, url) =>
                            Container(color: scheme.surfaceContainerHighest),
                        errorWidget: (context, url, error) => CachedNetworkImage(
                          imageUrl: 'https://i.ytimg.com/vi/${video.id.value}/hqdefault.jpg',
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
                      if (video.duration != null)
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
                              _fmtDuration(video.duration!),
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
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600, height: 1.3),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    video.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_fmtViews(video.engagement.viewCount)}${video.uploadDate != null ? ' • ${_fmtDate(video.uploadDate!)}' : ''}',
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
  }

  String _fmtViews(int v) {
    // Strip a trailing ".0" so "7.0M" renders as "7M".
    String compact(double n, String suffix) {
      var s = n.toStringAsFixed(1);
      if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
      return '$s$suffix views';
    }

    if (v >= 1000000) return compact(v / 1000000, 'M');
    if (v >= 1000) return compact(v / 1000, 'K');
    return '$v views';
  }

  String _fmtDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) return '${d.inHours}:$m:$s';
    return '$m:$s';
  }

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.videoId, required this.message});
  final String videoId;
  final String message;

  Future<void> _openInBrowser(BuildContext context) async {
    final uri = Uri.parse('https://www.youtube.com/watch?v=$videoId');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Could not open browser')));
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to open: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isRestriction =
        message.toLowerCase().contains('restriction') ||
        message.toLowerCase().contains('age') ||
        message.toLowerCase().contains('sign in') ||
        message.toLowerCase().contains('unplayable');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: isRestriction ? scheme.primaryContainer : scheme.errorContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isRestriction ? Icons.lock_outline_rounded : Icons.error_outline_rounded,
                size: 36,
                color: isRestriction ? scheme.onPrimaryContainer : scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              isRestriction ? 'Age-Restricted Video' : 'Failed to load video',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isRestriction
                  ? 'YouTube requires account age verification on their servers to stream this content.'
                  : message,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (isRestriction) ...[
              FilledButton.icon(
                onPressed: () => _openInBrowser(context),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Watch on YouTube / Browser'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => context.read<PlayerBloc>().add(PlayerRetryRequested(videoId)),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry Stream'),
              ),
            ] else ...[
              FilledButton.icon(
                onPressed: () => context.read<PlayerBloc>().add(PlayerRetryRequested(videoId)),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlayerDownloadButton extends StatelessWidget {
  const _PlayerDownloadButton({required this.detail});
  final VideoDetail detail;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DownloadsBloc, DownloadsState>(
      builder: (context, state) {
        final items = state.items.where((i) => i.videoId == detail.videoId).toList();
        final downloading = items.any((i) => i.isActive);
        final completed = items.any((i) => i.isCompleted);

        if (downloading) {
          final active = items.firstWhere((i) => i.isActive);
          final label = switch (active.status) {
            DownloadStatus.downloading => '${(active.progress * 100).toInt()}%',
            DownloadStatus.merging => 'Merging…',
            _ => 'Queued',
          };
          return FilledButton.tonalIcon(
            onPressed: () => Navigator.of(context).push(DownloadsScreen.route()),
            icon: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: active.status == DownloadStatus.downloading
                    ? active.progress
                    : null,
              ),
            ),
            label: Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          );
        }

        if (completed) {
          return FilledButton.tonalIcon(
            onPressed: () => Navigator.of(context).push(DownloadsScreen.route()),
            icon: const Icon(Icons.check_circle_rounded, size: 18),
            label: const Text(
              'Downloaded',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          );
        }

        final paused = items.any(
          (i) =>
              i.status == DownloadStatus.paused ||
              i.status == DownloadStatus.failed,
        );

        return FilledButton.tonalIcon(
          onPressed: () => DownloadSheet.show(context, detail: detail),
          icon: Icon(
            paused ? Icons.download_for_offline_outlined : Icons.download_rounded,
            size: 18,
          ),
          label: Text(
            paused ? 'Resume download' : 'Download',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
        );
      },
    );
  }
}

class _PlayerShareButton extends StatelessWidget {
  const _PlayerShareButton({required this.videoId, required this.title});
  final String videoId;
  final String title;

  Future<void> _share(BuildContext context) async {
    final url = 'https://www.youtube.com/watch?v=$videoId';
    try {
      await SharePlus.instance.share(ShareParams(text: '$title\n$url'));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: url));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video link copied to clipboard'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => _share(context),
      icon: const Icon(Icons.share_rounded, size: 18),
      label: const Text('Share', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
