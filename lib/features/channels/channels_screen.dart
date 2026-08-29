import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
    return BlocBuilder<SavedChannelsBloc, SavedChannelsState>(
      builder: (context, state) {
        switch (state.status) {
          case SavedChannelsStatus.initial:
          case SavedChannelsStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case SavedChannelsStatus.failure:
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline_rounded,
                        size: 64, color: Colors.red[300]),
                    const SizedBox(height: 16),
                    const Text('Could not load your subscriptions',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => context
                          .read<SavedChannelsBloc>()
                          .add(const SavedChannelsLoadRequested()),
                      icon: const Icon(Icons.refresh_rounded),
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
            return _SubscriptionsGrid(channels: state.channels);
        }
      },
    );
  }
}

class _SubscriptionsGrid extends StatelessWidget {
  const _SubscriptionsGrid({required this.channels});
  final List<SavedChannel> channels;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 130,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.8,
      ),
      itemCount: channels.length,
      itemBuilder: (context, index) {
        final channel = channels[index];
        return ChannelGridTile(
          channel: channel,
          onTap: () => Navigator.of(context).push(
            ChannelDetailScreen.route(channel.channelId),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.subscriptions_outlined,
                size: 72, color: Colors.grey[400]),
            const SizedBox(height: 16),
            const Text('No subscriptions yet',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              'Search YouTube and open a channel, then tap Subscribe to save it here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}