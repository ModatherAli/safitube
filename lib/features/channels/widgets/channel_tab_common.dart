library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/saved_channel.dart';
import '../bloc/channel_detail_bloc.dart';
import '../bloc/channel_detail_event.dart';
import '../bloc/channel_detail_state.dart';
import '../bloc/saved_channels_bloc.dart';
import '../bloc/saved_channels_event.dart';
import '../bloc/saved_channels_state.dart';

/// Pagination mixin: dispatches a next-page request when the user scrolls
/// near the bottom. Previously copy-pasted into three tab states.
mixin ChannelTabPagination<T extends StatefulWidget> on State<T> {
  late final ScrollController scrollController = ScrollController()
    ..addListener(_dispatchNextPage);

  ChannelTab get paginationTab;

  void _dispatchNextPage() {
    if (!scrollController.hasClients) return;
    if (scrollController.position.extentAfter < 600) {
      context.read<ChannelDetailBloc>().add(
        ChannelTabNextPageRequested(paginationTab),
      );
    }
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }
}

/// Dispatches a full channel reload and resolves when the bloc reaches
/// success again (bounded so the spinner never hangs forever).
Future<void> refreshChannel(BuildContext context) async {
  final bloc = context.read<ChannelDetailBloc>();
  final channelId = bloc.state.channelId;
  if (channelId.isEmpty) return;
  bloc.add(ChannelDetailRefreshRequested(channelId));
  await bloc.stream
      .firstWhere((s) => s.status == ChannelDetailStatus.success)
      .timeout(const Duration(seconds: 10), onTimeout: () => bloc.state);
}

/// Sort row (Latest / Popular / Oldest) shown on video-like tabs.
class ChannelTabFilterBar extends StatelessWidget {
  const ChannelTabFilterBar({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final ChannelSortOption? selected;
  final ValueChanged<ChannelSortOption> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget chip(String label, ChannelSortOption option) {
      final isSelected = (selected ?? ChannelSortOption.latest) == option;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(
          label: Text(label),
          selected: isSelected,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          labelStyle: TextStyle(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
          selectedColor: scheme.primaryContainer,
          onSelected: (_) => onSelected(option),
        ),
      );
    }

    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          chip('Latest', ChannelSortOption.latest),
          chip('Popular', ChannelSortOption.popular),
          chip('Oldest', ChannelSortOption.oldest),
        ],
      ),
    );
  }
}

/// Spinner footer shown while the next page loads.
class ChannelTabFooter extends StatelessWidget {
  const ChannelTabFooter({super.key, required this.isLoadingMore});

  final bool isLoadingMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: isLoadingMore
            ? const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const SizedBox(height: 26),
      ),
    );
  }
}

/// Pinned tab bar inside the sliver header.
class SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  SliverTabBarDelegate(this.tabBar);
  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
            width: 1,
          ),
        ),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant SliverTabBarDelegate oldDelegate) => true;
}

/// Subscribe / Unsubscribe toggle shared by the channel header, the player
/// and the channel tiles. Single source of truth for the toggle + snackbar
/// choreography (previously triplicated).
class ChannelSubscribeButton extends StatelessWidget {
  const ChannelSubscribeButton({
    super.key,
    required this.channelId,
    required this.title,
    this.logoUrl = '',
    this.bannerUrl = '',
    this.subscriberCount,
    this.dense = false,
  });

  final String channelId;
  final String title;
  final String logoUrl;
  final String bannerUrl;
  final int? subscriberCount;

  /// True for the smaller variant used inside the player's channel row.
  final bool dense;

  void _toggle(BuildContext context) {
    final bloc = context.read<SavedChannelsBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = bloc.state.isSaved(channelId);

    if (saved) {
      bloc.add(RemoveChannelRequested(channelId));
      messenger.showSnackBar(
        SnackBar(
          content: Text('Unsubscribed from $title'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      bloc.add(
        SaveChannelRequested(
          SavedChannel(
            channelId: channelId,
            title: title,
            logoUrl: logoUrl,
            bannerUrl: bannerUrl,
            subscriberCount: subscriberCount,
            savedAt: DateTime.now(),
          ),
        ),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text('Subscribed to $title'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final height = dense ? 34.0 : 40.0;

    return BlocBuilder<SavedChannelsBloc, SavedChannelsState>(
      builder: (context, state) {
        final saved = state.isSaved(channelId);
        return SizedBox(
          height: height,
          child: saved
              ? OutlinedButton(
                  onPressed: () => _toggle(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    side: BorderSide(color: scheme.outlineVariant),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    'Subscribed',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              : FilledButton(
                  onPressed: () => _toggle(context),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Text(
                    'Subscribe',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
        );
      },
    );
  }
}
