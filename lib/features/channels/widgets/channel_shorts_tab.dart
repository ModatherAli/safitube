import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/utils/thumbnails.dart';
import '../bloc/channel_detail_state.dart';
import 'channel_tab_common.dart';
import 'channel_videos_tab.dart';

/// Shorts tab: vertical 9:16 grid.
class ChannelShortsTabView extends StatefulWidget {
  const ChannelShortsTabView({
    super.key,
    required this.tab,
    required this.data,
  });

  final ChannelTab tab;
  final ChannelTabData data;

  @override
  State<ChannelShortsTabView> createState() => _ChannelShortsTabViewState();
}

class _ChannelShortsTabViewState extends State<ChannelShortsTabView>
    with ChannelTabPagination {
  @override
  ChannelTab get paginationTab => widget.tab;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = widget.data;
    final shorts = data.items;

    if (shorts.isEmpty && data.isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (shorts.isEmpty) {
      return const ChannelEmptyTab(
        icon: Icons.movie_outlined,
        message: 'No shorts found',
      );
    }

    return RefreshIndicator.adaptive(
      onRefresh: () => refreshChannel(context),
      child: GridView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        controller: scrollController,
        padding: const EdgeInsets.only(left: 12, right: 12, top: 12, bottom: 16),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 150,
          childAspectRatio: 9 / 16,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        itemCount: shorts.length + 1,
        itemBuilder: (context, index) {
          if (index >= shorts.length) {
            return ChannelTabFooter(isLoadingMore: data.isLoadingMore);
          }
          final item = shorts[index];
          return InkWell(
            onTap: () => context.openVideo(item.videoId, title: item.title),
            borderRadius: BorderRadius.circular(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    item.thumbnailUrl.isNotEmpty
                        ? item.thumbnailUrl
                        : videoThumbnail(item.videoId),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) =>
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
