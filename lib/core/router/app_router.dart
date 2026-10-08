import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/channels/channel_detail_screen.dart';
import '../../features/channels/channels_screen.dart';
import '../../features/downloads/downloads_screen.dart';
import '../../features/downloads/local_player_screen.dart';
import '../../features/general/general_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/search_result_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/player/player_screen.dart';
import '../../features/playlists/playlist_screen.dart';
import '../../app_shell.dart';
import '../../domain/entities/download.dart';

/// App-wide navigation.
///
/// Tab state is preserved via [StatefulShellRoute.indexedStack]; content
/// screens (search/channel/video/playlist) live outside the shell so they
/// cover the bottom bar, matching the previous full-screen push behavior.
final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AppShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/channels',
              builder: (context, state) => const ChannelsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/library',
              builder: (context, state) => const LibraryScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const GeneralScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/search',
      builder: (context, state) =>
          SearchResultScreen(query: state.uri.queryParameters['q'] ?? ''),
    ),
    GoRoute(
      path: '/channel/:id',
      builder: (context, state) =>
          ChannelDetailScreen(channelId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/video/:id',
      builder: (context, state) => PlayerScreen(
        videoId: state.pathParameters['id']!,
        initialTitle: state.uri.queryParameters['title'],
      ),
    ),
    GoRoute(
      path: '/playlist/:id',
      builder: (context, state) =>
          PlaylistScreen(playlistId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/downloads',
      builder: (context, state) => const DownloadsScreen(),
    ),
    GoRoute(
      path: '/local-player',
      builder: (context, state) {
        final item = state.extra;
        if (item is DownloadItem) return LocalPlayerScreen(item: item);
        // Deep link without payload — nothing to play; go home.
        return const HomeScreen();
      },
    ),
  ],
);

/// Helpers so call sites read as intent, not URL plumbing.
extension AppNavigation on BuildContext {
  void openSearch(String query) =>
      push('/search?q=${Uri.encodeComponent(query)}');

  void openChannel(String channelId) => push('/channel/$channelId');

  void openVideo(String videoId, {String? title}) => push(
    '/video/$videoId${title != null && title.isNotEmpty ? '?title=${Uri.encodeComponent(title)}' : ''}',
  );

  /// Replaces the current video route — chaining related videos must not
  /// grow the navigation stack unboundedly.
  void replaceVideo(String videoId, {String? title}) => pushReplacement(
    '/video/$videoId${title != null && title.isNotEmpty ? '?title=${Uri.encodeComponent(title)}' : ''}',
  );

  void openPlaylist(String playlistId) => push('/playlist/$playlistId');

  void openDownloads() => push('/downloads');
}
