import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/widgets/shimmer_loading.dart';
import '../channels/channel_detail_screen.dart';
import '../player/player_screen.dart';
import '../playlists/playlist_screen.dart';
import 'bloc/search_bloc.dart';
import 'bloc/search_event.dart';
import 'bloc/search_state.dart';
import 'data/models/search_item.dart';
import 'data/search_history_store.dart';
import 'data/youtube_explode_repository.dart';
import 'widgets/channel_tile.dart';
import 'widgets/playlist_tile.dart';
import 'widgets/video_tile.dart';

enum SearchFilter { all, videos, channels, playlists }

class SearchResultScreen extends StatelessWidget {
  const SearchResultScreen({super.key, required this.query});
  final String query;

  static Route<void> route(String query) {
    return MaterialPageRoute(builder: (context) => SearchResultScreen(query: query));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SearchBloc(
        repository: YoutubeExplodeRepository(),
      )..add(SearchRequested(query)),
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
  late final FocusNode _focusNode;
  late final ScrollController _scrollController;
  late String _currentQuery;
  SearchFilter _selectedFilter = SearchFilter.all;

  @override
  void initState() {
    super.initState();
    _currentQuery = widget.initialQuery;
    _controller = TextEditingController(text: widget.initialQuery);
    _focusNode = FocusNode();
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    // Trigger next page when within 300px of the bottom.
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 300) {
      context.read<SearchBloc>().add(const SearchNextPageRequested());
    }
  }

  void _onSearchSubmitted(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty || trimmed == _currentQuery) {
      _focusNode.unfocus();
      return;
    }
    setState(() {
      _currentQuery = trimmed;
      _selectedFilter = SearchFilter.all;
    });
    SearchHistoryStore.add(trimmed);
    _focusNode.unfocus();
    // Reset the list so the new query starts from the top.
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    context.read<SearchBloc>().add(SearchRequested(trimmed));
  }

  Future<void> _onRefresh() async {
    final query = _currentQuery.trim();
    if (query.isEmpty) return;
    context.read<SearchBloc>().add(SearchRequested(query));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: _buildAppBar(scheme, theme),
      body: BlocBuilder<SearchBloc, SearchState>(
        builder: (context, state) {
          switch (state.status) {
            case SearchStatus.initial:
            case SearchStatus.loading:
              // An empty query never fires a search: show the landing hint
              // with the field focused instead of an endless skeleton.
              if (_currentQuery.trim().isEmpty) {
                return _SearchLanding(focusNode: _focusNode);
              }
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
              return _buildSuccessContent(state);
          }
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(ColorScheme scheme, ThemeData theme) {
    return AppBar(
      backgroundColor: theme.scaffoldBackgroundColor,
      elevation: 0,
      scrolledUnderElevation: 1,
      shadowColor: scheme.shadow.withValues(alpha: 0.1),
      titleSpacing: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_rounded, color: scheme.onSurface),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Padding(
        padding: const EdgeInsets.only(right: 16),
        child: _SearchTextField(
          controller: _controller,
          focusNode: _focusNode,
          onSubmitted: _onSearchSubmitted,
          scheme: scheme,
          theme: theme,
        ),
      ),
    );
  }

  Widget _buildSkeletonLoader() {
    return ListView.builder(
      padding: const EdgeInsets.only(top: 4),
      itemCount: 8,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        return index == 0 ? const ChannelTileSkeleton() : const VideoTileSkeleton();
      },
    );
  }

  Widget _buildSuccessContent(SearchState state) {
    final videoCount = state.items.whereType<VideoSearchItem>().length;
    final channelCount = state.items.whereType<ChannelSearchItem>().length;
    final playlistCount = state.items.whereType<PlaylistSearchItem>().length;

    final filteredItems = state.items.where((item) {
      return switch (_selectedFilter) {
        SearchFilter.all => true,
        SearchFilter.videos => item is VideoSearchItem,
        SearchFilter.channels => item is ChannelSearchItem,
        SearchFilter.playlists => item is PlaylistSearchItem,
      };
    }).toList();

    return Column(
      children: [
        // ── Filter chips ──────────────────────────────────────────
        _FilterBar(
          selectedFilter: _selectedFilter,
          totalCount: state.items.length,
          videoCount: videoCount,
          channelCount: channelCount,
          playlistCount: playlistCount,
          onFilterChanged: (f) {
            HapticFeedback.selectionClick();
            setState(() => _selectedFilter = f);
          },
        ),
        const Divider(height: 1),

        // ── Results list ──────────────────────────────────────────
        Expanded(
          child: filteredItems.isEmpty
              ? _EmptyFilterView(filterName: _selectedFilter.name)
              : RefreshIndicator.adaptive(
                  onRefresh: _onRefresh,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    controller: _scrollController,
                    padding: const EdgeInsets.only(bottom: 20),
                    itemCount:
                        filteredItems.length +
                        (state.isLoadingMore || state.hasMore ? 1 : 0),
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    itemBuilder: (context, index) {
                      if (index >= filteredItems.length) {
                        // Footer: spinner while loading more, retry hint on
                        // a failed page.
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: state.isLoadingMore
                                ? const SizedBox(
                                    width: 26,
                                    height: 26,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : state.errorMessage != null
                                    ? TextButton.icon(
                                        onPressed: _onRefresh,
                                        icon: const Icon(Icons.refresh_rounded,
                                            size: 16),
                                        label: const Text('Retry'),
                                      )
                                    : const SizedBox(height: 26),
                          ),
                        );
                      }
                      final item = filteredItems[index];
                      return switch (item) {
                        VideoSearchItem() => VideoTile(
                          item: item,
                          onTap: () => Navigator.of(
                            context,
                          ).push(PlayerScreen.route(item.videoId, title: item.title)),
                        ),
                        ChannelSearchItem() => ChannelTile(
                          item: item,
                          onTap: () =>
                              Navigator.of(context).push(ChannelDetailScreen.route(item.channelId)),
                        ),
                        PlaylistSearchItem() => PlaylistTile(
                          item: item,
                          onTap: () =>
                              Navigator.of(context).push(PlaylistScreen.route(item.playlistId)),
                        ),
                      };
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Refined search text field
// ─────────────────────────────────────────────────────────────────────────────
class _SearchTextField extends StatelessWidget {
  const _SearchTextField({
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
    required this.scheme,
    required this.theme,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onSubmitted;
  final ColorScheme scheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: focusNode,
      builder: (context, _) {
        return ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, child) {
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 44,
              decoration: BoxDecoration(
                color: focusNode.hasFocus ? scheme.surface : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: focusNode.hasFocus
                      ? scheme.primary.withValues(alpha: 0.7)
                      : scheme.outlineVariant,
                  width: focusNode.hasFocus ? 1.5 : 1.0,
                ),
                boxShadow: focusNode.hasFocus
                    ? [
                        BoxShadow(
                          color: scheme.primary.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textInputAction: TextInputAction.search,
                onSubmitted: onSubmitted,
                cursorColor: scheme.primary,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  fontSize: 15,
                ),
                decoration: InputDecoration(
                  hintText: 'Search YouTube…',
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                    fontSize: 15,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 10),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: focusNode.hasFocus ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  suffixIcon: value.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded, size: 18, color: scheme.onSurfaceVariant),
                          onPressed: () => controller.clear(),
                        )
                      : null,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Filter bar
// ─────────────────────────────────────────────────────────────────────────────
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.selectedFilter,
    required this.totalCount,
    required this.videoCount,
    required this.channelCount,
    required this.playlistCount,
    required this.onFilterChanged,
  });

  final SearchFilter selectedFilter;
  final int totalCount;
  final int videoCount;
  final int channelCount;
  final int playlistCount;
  final ValueChanged<SearchFilter> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 48,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          _Chip(
            label: 'All',
            count: totalCount,
            isSelected: selectedFilter == SearchFilter.all,
            onTap: () => onFilterChanged(SearchFilter.all),
            scheme: scheme,
          ),
          const SizedBox(width: 8),
          if (videoCount > 0) ...[
            _Chip(
              label: 'Videos',
              count: videoCount,
              isSelected: selectedFilter == SearchFilter.videos,
              onTap: () => onFilterChanged(SearchFilter.videos),
              scheme: scheme,
            ),
            const SizedBox(width: 8),
          ],
          if (channelCount > 0) ...[
            _Chip(
              label: 'Channels',
              count: channelCount,
              isSelected: selectedFilter == SearchFilter.channels,
              onTap: () => onFilterChanged(SearchFilter.channels),
              scheme: scheme,
            ),
            const SizedBox(width: 8),
          ],
          if (playlistCount > 0)
            _Chip(
              label: 'Playlists',
              count: playlistCount,
              isSelected: selectedFilter == SearchFilter.playlists,
              onTap: () => onFilterChanged(SearchFilter.playlists),
              scheme: scheme,
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
    required this.scheme,
  });

  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? scheme.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? scheme.primary : scheme.outlineVariant,
                  width: 1.2,
                ),
              ),
              child: Text(
                '$label  $count',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? scheme.onPrimary : scheme.onSurfaceVariant,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Landing state for a search screen opened without a query
// ─────────────────────────────────────────────────────────────────────────────
class _SearchLanding extends StatelessWidget {
  const _SearchLanding({required this.focusNode});
  final FocusNode focusNode;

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
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.travel_explore_rounded, size: 38, color: scheme.primary),
            ),
            const SizedBox(height: 20),
            Text(
              'Search YouTube',
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              'Find videos, channels and playlists.\nTap the search bar above to start.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => focusNode.requestFocus(),
              icon: const Icon(Icons.keyboard_alt_outlined, size: 18),
              label: const Text('Type a search'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Empty / Error states
// ─────────────────────────────────────────────────────────────────────────────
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
              child: Icon(Icons.search_off_rounded, size: 38, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            Text(
              'No results for "$query"',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Try checking for typos or using different keywords.',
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
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 14),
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
              decoration: BoxDecoration(color: scheme.errorContainer, shape: BoxShape.circle),
              child: Icon(Icons.error_outline_rounded, size: 38, color: scheme.onErrorContainer),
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
              onPressed: () => context.read<SearchBloc>().add(SearchRequested(query)),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
