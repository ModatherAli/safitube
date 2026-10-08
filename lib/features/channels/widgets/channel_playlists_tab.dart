import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../bloc/channel_detail_state.dart';
import 'channel_tab_common.dart';
import 'channel_videos_tab.dart';

/// Playlists tab: paginated card list.
class ChannelPlaylistsTabView extends StatefulWidget {
  const ChannelPlaylistsTabView({super.key, required this.data});

  final ChannelPlaylistTabData data;

  @override
  State<ChannelPlaylistsTabView> createState() =>
      _ChannelPlaylistsTabViewState();
}

class _ChannelPlaylistsTabViewState extends State<ChannelPlaylistsTabView>
    with ChannelTabPagination {
  @override
  ChannelTab get paginationTab => ChannelTab.playlists;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final data = widget.data;
    final playlists = data.items;

    if (playlists.isEmpty && data.isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (playlists.isEmpty) {
      return const ChannelEmptyTab(
        icon: Icons.playlist_play_rounded,
        message: 'No playlists found',
      );
    }

    return RefreshIndicator.adaptive(
      onRefresh: () => refreshChannel(context),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        controller: scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: playlists.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index >= playlists.length) {
            return ChannelTabFooter(isLoadingMore: data.isLoadingMore);
          }
          final pl = playlists[index];
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.openPlaylist(pl.playlistId),
              child: Row(
                children: [
                  SizedBox(
                    width: 130,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (pl.thumbnailUrl.isNotEmpty)
                            CachedNetworkImage(
                              imageUrl: pl.thumbnailUrl,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: scheme.surfaceContainerHighest,
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: scheme.surfaceContainerHighest,
                              ),
                            )
                          else
                            Container(color: scheme.surfaceContainerHighest),
                          Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            width: 42,
                            child: Container(
                              color: Colors.black.withValues(alpha: 0.65),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.playlist_play_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  if (pl.videoCountLabel.isNotEmpty)
                                    Text(
                                      pl.videoCountLabel,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 6,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pl.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Playlist',
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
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
