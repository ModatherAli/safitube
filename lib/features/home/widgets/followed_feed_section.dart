import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/injector.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/resilient_thumbnail.dart';
import '../../../domain/repositories/channel_repository.dart';
import '../../../domain/entities/saved_video.dart';
import '../../../domain/repositories/subscription_repository.dart';
import '../../library/bloc/watch_later_bloc.dart';
import '../../library/bloc/watch_later_event.dart';
import '../bloc/followed_feed_bloc.dart';
import '../bloc/followed_feed_event.dart';
import '../bloc/followed_feed_state.dart';

/// "Latest from your channels" — a single, strictly chronological section
/// sourced only from channels the user follows. No algorithm, no infinite
/// scroll: one cached fetch per channel, merged and capped.
class FollowedFeedSection extends StatelessWidget {
  const FollowedFeedSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;

    return BlocProvider(
      create: (context) => FollowedFeedBloc(
        subscriptionRepository: getIt<SubscriptionRepository>(),
        channelRepository: getIt<ChannelRepository>(),
      )..add(const FollowedFeedRequested()),
      child: BlocBuilder<FollowedFeedBloc, FollowedFeedState>(
        builder: (context, state) {
          switch (state.status) {
            case FollowedFeedStatus.initial:
            case FollowedFeedStatus.loading:
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
              );
            case FollowedFeedStatus.failure:
              if (state.videos.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      state.errorMessage ?? 'Could not load your feed.',
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }
              continue showFeed;
            showFeed:
            case FollowedFeedStatus.loaded:
              // Nothing followed (or nothing published): stay invisible so
              // the Discover tab keeps its calm, search-first character.
              if (state.videos.isEmpty) return const SizedBox.shrink();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(
                    height: 40,
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Latest from your channels',
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (state.isRefreshing)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        IconButton(
                          tooltip: 'Refresh feed',
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                          onPressed: () => context
                              .read<FollowedFeedBloc>()
                              .add(const FollowedFeedRefreshRequested()),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  for (final video in state.videos)
                    _FeedRow(video: video),
                ],
              );
          }
        },
      ),
    );
  }
}

class _FeedRow extends StatelessWidget {
  const _FeedRow({required this.video});

  final FeedVideo video;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: () => context.openVideo(video.videoId, title: video.title),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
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
                    video.channelTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (video.uploadDateLabel.isNotEmpty)
                    Text(
                      video.uploadDateLabel,
                      maxLines: 1,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Save to Watch Later',
              icon: Icon(
                Icons.bookmark_border_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              onPressed: () {
                context.read<WatchLaterBloc>().add(
                  WatchLaterToggled(
                    SavedVideo(
                      videoId: video.videoId,
                      title: video.title,
                      channelId: video.channelId,
                      author: video.channelTitle,
                      thumbnailUrl: video.thumbnailUrl,
                      durationLabel: video.durationLabel,
                      savedAt: DateTime.now(),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
