import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/router/app_router.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/resilient_thumbnail.dart';
import '../../domain/entities/saved_video.dart';
import 'bloc/watch_later_event.dart';
import 'bloc/watch_progress_bloc.dart';
import 'bloc/watch_progress_event.dart';
import 'bloc/watch_progress_state.dart';
import '../downloads/bloc/downloads_bloc.dart';
import '../downloads/bloc/downloads_state.dart';
import 'bloc/watch_later_bloc.dart';
import 'bloc/watch_later_state.dart';

/// The Library tab: everything the user deliberately saved — continue
/// watching, Watch Later, and downloads — in one calm place.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<WatchLaterBloc>().add(const WatchLaterLoadRequested());
          context
              .read<WatchProgressBloc>()
              .add(const WatchProgressLoadRequested());
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: const [
            _ContinueWatchingSection(),
            _DownloadsEntry(),
            Divider(height: 1),
            _WatchLaterSection(),
          ],
        ),
      ),
    );
  }
}

class _ContinueWatchingSection extends StatefulWidget {
  const _ContinueWatchingSection();

  @override
  State<_ContinueWatchingSection> createState() =>
      _ContinueWatchingSectionState();
}

class _ContinueWatchingSectionState extends State<_ContinueWatchingSection> {
  @override
  void initState() {
    super.initState();
    // Re-read on every visit to the tab — the playback session writes
    // progress continuously, so bloc state goes stale while away.
    context.read<WatchProgressBloc>().add(const WatchProgressLoadRequested());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;

    return BlocBuilder<WatchProgressBloc, WatchProgressState>(
      builder: (context, state) {
        if (state.entries.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text('Continue watching', style: text.titleMedium),
            ),
            SizedBox(
              height: 190,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: state.entries.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final entry = state.entries[index];
                  final progress = (entry.duration != null &&
                          entry.duration!.inMilliseconds > 0)
                      ? (entry.position.inMilliseconds /
                            entry.duration!.inMilliseconds)
                      : 0.0;
                  return SizedBox(
                    width: 220,
                    child: InkWell(
                      onTap: () => context.openVideo(entry.videoId, title: entry.title),
                      borderRadius: BorderRadius.circular(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: AspectRatio(
                                  aspectRatio: 16 / 9,
                                  child: ResilientThumbnail(
                                    candidates: [
                                      if (entry.thumbnailUrl.isNotEmpty)
                                        entry.thumbnailUrl,
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: LinearProgressIndicator(
                                  value: progress.clamp(0.0, 1.0),
                                  minHeight: 3,
                                  backgroundColor: Colors.black38,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            entry.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Resumes at ${formatDuration(entry.position)}'
                            '${entry.author.isNotEmpty ? ' · ${entry.author}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

class _DownloadsEntry extends StatelessWidget {
  const _DownloadsEntry();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<DownloadsBloc, DownloadsState>(
      builder: (context, state) {
        final active = state.items.where((i) => i.isActive).length;
        final completed = state.items.where((i) => i.isCompleted).length;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          leading: Icon(
            Icons.download_rounded,
            color: theme.colorScheme.primary,
          ),
          title: const Text('Downloads'),
          subtitle: active > 0
              ? Text('$active downloading · $completed saved')
              : Text('$completed saved'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: context.openDownloads,
        );
      },
    );
  }
}

class _WatchLaterSection extends StatelessWidget {
  const _WatchLaterSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return BlocBuilder<WatchLaterBloc, WatchLaterState>(
      builder: (context, state) {
        switch (state.status) {
          case WatchLaterStatus.initial:
          case WatchLaterStatus.loading:
            return const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            );
          case WatchLaterStatus.failure:
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  state.errorMessage ?? 'Could not load Watch Later.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          case WatchLaterStatus.loaded:
            if (state.videos.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 40,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.bookmark_border_rounded,
                      size: 40,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Nothing saved yet',
                      style: text.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Long-press any video and choose Watch Later, or use '
                      'the save button in the player.',
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Text('Watch Later', style: text.titleMedium),
                ),
                for (final video in state.videos)
                  _WatchLaterRow(video: video),
              ],
            );
        }
      },
    );
  }
}

class _WatchLaterRow extends StatelessWidget {
  const _WatchLaterRow({required this.video});

  final SavedVideo video;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;

    return Dismissible(
      key: ValueKey('watch-later-${video.videoId}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: scheme.errorContainer,
        child: Icon(Icons.delete_outline_rounded, color: scheme.onErrorContainer),
      ),
      onDismissed: (_) =>
          context.read<WatchLaterBloc>().add(WatchLaterRemoveRequested(video.videoId)),
      child: InkWell(
        onTap: () => context.openVideo(video.videoId, title: video.title),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 148,
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: ResilientThumbnail(
                          candidates: [
                            if (video.thumbnailUrl.isNotEmpty)
                              video.thumbnailUrl,
                          ],
                        ),
                      ),
                    ),
                    if (video.durationLabel.isNotEmpty)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            video.durationLabel,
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
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      video.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove from Watch Later',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => context
                    .read<WatchLaterBloc>()
                    .add(WatchLaterRemoveRequested(video.videoId)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
