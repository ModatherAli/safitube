import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'bloc/search_bloc.dart';
import 'bloc/search_event.dart';
import 'bloc/search_state.dart';
import 'data/models/search_item.dart';
import 'data/youtube_explode_repository.dart';
import 'widgets/channel_tile.dart';
import 'widgets/video_tile.dart';
import '../channels/channel_detail_screen.dart';
import '../player/player_screen.dart';

class SearchResultScreen extends StatelessWidget {
  const SearchResultScreen({super.key, required this.query});
  final String query;

  static Route<void> route(String query) {
    return MaterialPageRoute(builder: (context) => SearchResultScreen(query: query));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SearchBloc(repository: YoutubeExplodeRepository())
        ..add(SearchRequested(query)),
      child: SearchResultView(query: query),
    );
  }
}

class SearchResultView extends StatelessWidget {
  const SearchResultView({super.key, required this.query});
  final String query;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '"$query"',
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: BlocBuilder<SearchBloc, SearchState>(
        builder: (context, state) {
          switch (state.status) {
            case SearchStatus.initial:
            case SearchStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case SearchStatus.failure:
              return _ErrorView(
                query: query,
                message: state.errorMessage ?? 'Unknown error',
              );
            case SearchStatus.success:
              if (state.items.isEmpty) {
                return _EmptyView(query: query);
              }
              return _MixedList(items: state.items);
          }
        },
      ),
    );
  }
}

class _MixedList extends StatelessWidget {
  const _MixedList({required this.items});
  final List<SearchItem> items;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = items[index];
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
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.query});
  final String query;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off_rounded,
                size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No results for "$query"',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Try different keywords or check spelling.',
              style: TextStyle(color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
          ],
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 64, color: Colors.red[300]),
            const SizedBox(height: 16),
            const Text(
              'Something went wrong',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => context.read<SearchBloc>().add(
                    SearchRequested(query),
                  ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
