import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../channels/bloc/saved_channels_bloc.dart';
import '../../channels/bloc/saved_channels_event.dart';
import '../../channels/bloc/saved_channels_state.dart';
import '../../channels/data/models/saved_channel.dart';
import '../data/models/search_item.dart';

class ChannelTile extends StatelessWidget {
  const ChannelTile({super.key, required this.item, this.onTap});
  final ChannelSearchItem item;
  final VoidCallback? onTap;

  void _toggleSubscribe(BuildContext context) {
    final bloc = context.read<SavedChannelsBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final isSaved = bloc.state.isSaved(item.channelId);

    if (isSaved) {
      bloc.add(RemoveChannelRequested(item.channelId));
      messenger.showSnackBar(
        SnackBar(
          content: Text('Unsubscribed from ${item.name}'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      bloc.add(
        SaveChannelRequested(
          SavedChannel(
            channelId: item.channelId,
            title: item.name,
            logoUrl: item.thumbnailUrl,
            bannerUrl: '',
            subscriberCount: null,
            savedAt: DateTime.now(),
          ),
        ),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text('Subscribed to ${item.name}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Channel Avatar
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: scheme.outlineVariant, width: 1.5),
              ),
              child: ClipOval(
                child: CachedNetworkImage(
                  imageUrl: item.thumbnailUrl,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    color: scheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.person_rounded,
                      color: scheme.onSurfaceVariant,
                      size: 26,
                    ),
                  ),
                  errorWidget: (context, url, error) => Container(
                    color: scheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.person_rounded,
                      color: scheme.onSurfaceVariant,
                      size: 26,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),

            // Channel Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.videoCount} videos',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                  if (item.description.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      item.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),

            // Inline Subscribe / Subscribed button
            BlocBuilder<SavedChannelsBloc, SavedChannelsState>(
              builder: (context, state) {
                final isSaved = state.isSaved(item.channelId);
                return SizedBox(
                  height: 32,
                  child: isSaved
                      ? OutlinedButton(
                          onPressed: () => _toggleSubscribe(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            side: BorderSide(color: scheme.outlineVariant),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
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
                          onPressed: () => _toggleSubscribe(context),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Subscribe',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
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
