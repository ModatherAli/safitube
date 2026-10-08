import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/router/app_router.dart';
import '../../../core/utils/thumbnails.dart';
import '../../../core/widgets/resilient_thumbnail.dart';
import '../bloc/channel_detail_bloc.dart';
import '../bloc/channel_detail_event.dart';
import '../bloc/channel_detail_state.dart';
import 'channel_tab_common.dart';

/// Videos / Live tab: paginated rows with the sort filter bar.
class ChannelVideosTabView extends StatefulWidget {
  const ChannelVideosTabView({
    super.key,
    required this.tab,
    required this.data,
  });

  final ChannelTab tab;
  final ChannelTabData data;

  @override
  State<ChannelVideosTabView> createState() => _ChannelVideosTabViewState();
}

class _ChannelVideosTabViewState extends State<ChannelVideosTabView>
    with ChannelTabPagination {
  @override
  ChannelTab get paginationTab => widget.tab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final data = widget.data;
    final videos = data.items;

    return Column(
      children: [
        ChannelTabFilterBar(
          selected: data.selectedSort,
          onSelected: (sort) => context.read<ChannelDetailBloc>().add(
            ChannelTabSortChanged(widget.tab, sort),
          ),
        ),
        Expanded(
          child: data.isLoading
              ? const Center(
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : videos.isEmpty
              ? const ChannelEmptyTab(
                  icon: Icons.video_library_outlined,
                  message: 'No content found',
                )
              : RefreshIndicator.adaptive(
                  // Real refresh: awaits the bloc instead of a fake delay.
                  onRefresh: () => refreshChannel(context),
                  child: ListView.separated(
                    controller: scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: videos.length + 1,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    itemBuilder: (context, index) {
                      if (index >= videos.length) {
                        return ChannelTabFooter(
                          isLoadingMore: data.isLoadingMore,
                        );
                      }
                      final v = videos[index];
                      return InkWell(
                        onTap: () =>
                            context.openVideo(v.videoId, title: v.title),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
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
                                          candidates: videoThumbnailCandidates(
                                            v.videoId,
                                            v.thumbnailUrl,
                                          ),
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
                                    if (v.isLive)
                                      Positioned(
                                        left: 6,
                                        bottom: 6,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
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
                                                color: scheme
                                                    .onSurfaceVariant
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

/// Empty state used across channel content tabs.
class ChannelEmptyTab extends StatelessWidget {
  const ChannelEmptyTab({super.key, required this.icon, required this.message});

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
