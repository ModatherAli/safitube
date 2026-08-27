import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../channels/channel_detail_screen.dart';
import 'bloc/player_bloc.dart';
import 'bloc/player_event.dart';
import 'bloc/player_state.dart';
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
          PlayerBloc(repository: YoutubeExplodeVideoRepository())
            ..add(PlayerRequested(videoId)),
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

class _PlayerViewState extends State<PlayerView> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: BlocBuilder<PlayerBloc, PlayerState>(
          builder: (context, state) {
            final title = state.detail?.title ?? widget.initialTitle ?? 'Player';
            return Text(title, overflow: TextOverflow.ellipsis);
          },
        ),
      ),
      body: BlocBuilder<PlayerBloc, PlayerState>(
        builder: (context, state) {
          switch (state.status) {
            case PlayerStatus.initial:
            case PlayerStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case PlayerStatus.failure:
              return _ErrorView(
                videoId: widget.videoId,
                message: state.errorMessage ?? 'Failed to load video',
              );
            case PlayerStatus.success:
              final detail = state.detail!;
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: VideoPlayerWidget(streamUrl: state.streamUrl!),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            detail.title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                _formatViews(detail.viewCount),
                                style: TextStyle(color: Colors.grey[600], fontSize: 13),
                              ),
                              if (detail.uploadDate != null) ...[
                                const Text(' • '),
                                Text(
                                  _formatDate(detail.uploadDate!),
                                  style: TextStyle(color: Colors.grey[600], fontSize: 13),
                                ),
                              ],
                              if (detail.isLive)
                                Container(
                                  margin: const EdgeInsets.only(left: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.red,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text('LIVE',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          InkWell(
                            onTap: () => Navigator.of(context).push(
                              ChannelDetailScreen.route(detail.channelId),
                            ),
                            borderRadius: BorderRadius.circular(12),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: Colors.grey[300],
                                  child: Text(
                                    detail.channelTitle.isNotEmpty
                                        ? detail.channelTitle[0].toUpperCase()
                                        : '?',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    detail.channelTitle,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const Icon(Icons.chevron_right_rounded),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Divider(height: 1),
                          const SizedBox(height: 8),
                          // Description expandable
                          if (detail.description.isNotEmpty)
                            InkWell(
                              onTap: () => setState(() => _expanded = !_expanded),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      detail.description,
                                      maxLines: _expanded ? null : 2,
                                      overflow: _expanded ? null : TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, height: 1.4),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _expanded ? 'Show less' : 'Show more',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 16),
                          if (state.related.isNotEmpty) ...[
                            const Text('Related',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (state.related.isNotEmpty)
                    SliverList.separated(
                      itemCount: state.related.length,
                      separatorBuilder: (context, index) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final v = state.related[index];
                        return _RelatedTile(video: v);
                      },
                    )
                  else
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              );
          }
        },
      ),
    );
  }

  String _formatViews(int v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M views';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K views';
    return '$v views';
  }

  String _formatDate(DateTime d) {
    return '${d.day}/${d.month}/${d.year}';
  }
}

class _RelatedTile extends StatelessWidget {
  const _RelatedTile({required this.video});
  final Video video;

  @override
  Widget build(BuildContext context) {
    final thumb = video.thumbnails.highResUrl;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        PlayerScreen.route(video.id.value, title: video.title),
      ),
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
                    imageUrl: thumb,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(color: Colors.grey[300]),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.grey[300],
                      child: const Icon(Icons.broken_image),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(video.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                  const SizedBox(height: 2),
                  Text(
                    video.duration != null ? _fmtDuration(video.duration!) : '',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmtDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) return '${d.inHours}:$m:$s';
    return '$m:$s';
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.videoId, required this.message});
  final String videoId;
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
            const Text('Failed to load video',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(message,
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () =>
                  context.read<PlayerBloc>().add(PlayerRetryRequested(videoId)),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
