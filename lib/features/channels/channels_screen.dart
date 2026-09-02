import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/widgets/shimmer_loading.dart';
import '../home/search_result_screen.dart';
import 'bloc/saved_channels_bloc.dart';
import 'bloc/saved_channels_event.dart';
import 'bloc/saved_channels_state.dart';
import 'channel_detail_screen.dart';
import 'data/models/saved_channel.dart';
import 'widgets/channel_grid_tile.dart';

class ChannelsScreen extends StatelessWidget {
  const ChannelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<SavedChannelsBloc, SavedChannelsState>(
          builder: (context, state) {
            switch (state.status) {
              case SavedChannelsStatus.initial:
              case SavedChannelsStatus.loading:
                return const _ChannelsSkeleton();
              case SavedChannelsStatus.failure:
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: scheme.errorContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.error_outline_rounded,
                            size: 36,
                            color: scheme.onErrorContainer,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Could not load your subscriptions',
                          style: text.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () => context
                              .read<SavedChannelsBloc>()
                              .add(const SavedChannelsLoadRequested()),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                );
              case SavedChannelsStatus.success:
                if (state.channels.isEmpty) {
                  return const _EmptyState();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Bar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                      child: Row(
                        children: [
                          Text(
                            'Subscriptions',
                            style: text.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${state.channels.length} channels',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),

                    // Grid
                    Expanded(
                      child: RefreshIndicator.adaptive(
                        onRefresh: () async {
                          final bloc = context.read<SavedChannelsBloc>();
                          bloc.add(const SavedChannelsLoadRequested());
                          await bloc.stream
                              .firstWhere(
                                (s) => s.status == SavedChannelsStatus.success,
                              )
                              .timeout(
                                const Duration(seconds: 10),
                                onTimeout: () => bloc.state,
                              );
                        },
                        child: _SubscriptionsGrid(channels: state.channels),
                      ),
                    ),
                  ],
                );
            }
          },
        ),
      ),
    );
  }
}

class _SubscriptionsGrid extends StatelessWidget {
  const _SubscriptionsGrid({required this.channels});
  final List<SavedChannel> channels;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 140,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        // Tall enough for avatar + 2-line title + subscriber line
        // (0.82 caused a ~15px RenderFlex overflow on 3-column layouts).
        childAspectRatio: 0.72,
      ),
      itemCount: channels.length,
      itemBuilder: (context, index) {
        final channel = channels[index];
        return ChannelGridTile(
          channel: channel,
          onTap: () => Navigator.of(
            context,
          ).push(ChannelDetailScreen.route(channel.channelId)),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.subscriptions_outlined,
                size: 38,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No Subscriptions Yet',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Search for your favorite YouTube channels and tap Subscribe to keep them all in one clean place.',
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () =>
                  Navigator.of(context).push(SearchResultScreen.route('')),
              icon: const Icon(Icons.search_rounded, size: 18),
              label: const Text('Discover Channels'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shimmer grid placeholder shown while subscriptions load.
class _ChannelsSkeleton extends StatelessWidget {
  const _ChannelsSkeleton();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 140,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemCount: 12,
      itemBuilder: (context, index) {
        return const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: ShimmerBox(borderRadius: 999),
            ),
            SizedBox(height: 8),
            ShimmerBox(height: 10, borderRadius: 5),
            SizedBox(height: 6),
            ShimmerBox(height: 8, borderRadius: 4),
          ],
        );
      },
    );
  }
}
