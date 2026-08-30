import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/widgets/shimmer_loading.dart';
import '../channels/channel_detail_screen.dart';
import '../player/player_screen.dart';
import 'bloc/search_bloc.dart';
import 'bloc/search_event.dart';
import 'bloc/search_state.dart';
import 'data/models/search_item.dart';
import 'data/search_history_store.dart';
import 'data/youtube_explode_repository.dart';
import 'widgets/channel_tile.dart';
import 'widgets/video_tile.dart';

enum SearchFilter { all, videos, channels }

class SearchResultScreen extends StatelessWidget {
  const SearchResultScreen({super.key, required this.query});
  final String query;

  static Route<void> route(String query) {
    return MaterialPageRoute(
      builder: (context) => SearchResultScreen(query: query),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SearchBloc(repository: YoutubeExplodeRepository())
        ..add(SearchRequested(query)),
      child: SearchResultView(initialQuery: query),
    );
  }
}

class SearchResultView extends StatefulWidget {
  const SearchResultView({super.key, required this.initialQuery});
  final String initialQuery;

  @override
  State<SearchResultView> createState() => _SearchResultViewState();
}

class _SearchResultViewState extends State<SearchResultView> {
  late final TextEditingController _controller;
  late String _currentQuery;
  SearchFilter _selectedFilter = SearchFilter.all;

  @override
  void initState() {
    super.initState();
    _currentQuery = widget.initialQuery;
    _controller = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onSearchSubmitted(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty || trimmed == _currentQuery) return;
    setState(() {
      _currentQuery = trimmed;
    });
    SearchHistoryStore.add(trimmed);
    context.read<SearchBloc>().add(SearchRequested(trimmed));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Container(
          height: 42,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            onSubmitted: _onSearchSubmitted,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search...',
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                builder: (context, value, child) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => _controller.clear(),
                  );
                },
              ),
            ),
          ),
        ),
      ),
      body: BlocBuilder<SearchBloc, SearchState>(
        builder: (context, state) {
          switch (state.status) {
            case SearchStatus.initial:
            case SearchStatus.loading:
              return _buildSkeletonLoader();
            case SearchStatus.failure:
              return _ErrorView(
                query: _currentQuery,
                message: state.errorMessage ?? 'Unknown error',
              );
            case SearchStatus.success:
              if (state.items.isEmpty) {
                return _EmptyView(query: _currentQuery);
              }
              return _buildSuccessContent(state.items);
          }
        },
      ),
    );
  }

  Widget _buildSkeletonLoader() {
    return ListView.builder(
      itemCount: 8,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        return index == 0 ? const ChannelTileSkeleton() : const VideoTileSkeleton();
      },
    );
  }

  Widget _buildSuccessContent(List<SearchItem> items) {
    final videoCount = items.whereType<VideoSearchItem>().length;
    final channelCount = items.whereType<ChannelSearchItem>().length;

    final filteredItems = items.where((item) {
      return switch (_selectedFilter) {
        SearchFilter.all => true,
        SearchFilter.videos => item is VideoSearchItem,
        SearchFilter.channels => item is ChannelSearchItem,
      };
    }).toList();

    return Column(
      children: [
        // Filter bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              _buildFilterChip(
                label: 'All',
                filter: SearchFilter.all,
                count: items.length,
              ),
              const SizedBox(width: 8),
              if (videoCount > 0)
                _buildFilterChip(
                  label: 'Videos',
                  filter: SearchFilter.videos,
                  count: videoCount,
                ),
              const SizedBox(width: 8),
              if (channelCount > 0)
                _buildFilterChip(
                  label: 'Channels',
                  filter: SearchFilter.channels,
                  count: channelCount,
                ),
            ],
          ),
        ),
        const Divider(height: 1),

        // Result list
        Expanded(
          child: filteredItems.isEmpty
              ? _EmptyFilterView(filterName: _selectedFilter.name)
              : ListView.separated(
                  itemCount: filteredItems.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1, indent: 16, endIndent: 16),
                  itemBuilder: (context, index) {
                    final item = filteredItems[index];
                    return switch (item) {
                      VideoSearchItem() => VideoTile(
                          item: item,
                          onTap: () => Navigator.of(context).push(
                            PlayerScreen.route(item.videoId, title: item.title),
                          ),
                        ),
                      ChannelSearchItem() => ChannelTile(
                          item: item,
                          onTap: () => Navigator.of(context).push(
                            ChannelDetailScreen.route(item.channelId),
                          ),
                        ),
                    };
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required String label,
    required SearchFilter filter,
    required int count,
  }) {
    final isSelected = _selectedFilter == filter;
    final scheme = Theme.of(context).colorScheme;

    return ChoiceChip(
      label: Text('$label ($count)'),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() => _selectedFilter = filter);
        }
      },
      showCheckmark: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      side: BorderSide(
        color: isSelected ? scheme.primary : scheme.outlineVariant,
      ),
      backgroundColor: scheme.surface,
      selectedColor: scheme.primaryContainer,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        color: isSelected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.query});
  final String query;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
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
                Icons.search_off_rounded,
                size: 38,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No results for "$query"',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Try checking for typos or searching for different keywords.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyFilterView extends StatelessWidget {
  const _EmptyFilterView({required this.filterName});
  final String filterName;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'No $filterName found for this search.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.query, required this.message});
  final String query;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 38,
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Something went wrong',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => context.read<SearchBloc>().add(
                    SearchRequested(query),
                  ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
