import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;

import '../../data/channels/channel_repository.dart';
import '../../data/downloads/download_service.dart';
import '../../data/downloads/stream_url_resolver.dart';
import '../../data/playlists/youtube_playlist_repository.dart';
import '../../data/search/innertube_search_repository.dart';
import '../../data/stores/hive_player_settings_repository.dart';
import '../../data/stores/hive_search_history_repository.dart';
import '../../data/stores/hive_subscription_repository.dart';
import '../../data/stores/hive_watch_later_repository.dart';
import '../../data/stores/hive_watch_progress_repository.dart';
import '../../data/videos/youtube_video_repository.dart';
import '../../domain/repositories/channel_repository.dart';
import '../../domain/repositories/player_settings_repository.dart';
import '../../domain/repositories/playlist_repository.dart';
import '../../domain/repositories/search_history_repository.dart';
import '../../domain/repositories/search_repository.dart';
import '../../domain/repositories/subscription_repository.dart';
import '../../domain/repositories/video_repository.dart';
import '../../domain/repositories/watch_later_repository.dart';
import '../../domain/repositories/watch_progress_repository.dart';
import '../../domain/usecases/resolve_subscription.dart';
import '../network/response_cache.dart';
import '../player/playback_session.dart';
import '../network/youtube_http.dart';

final getIt = GetIt.instance;

/// Registers all app-scoped singletons.
///
/// Repositories live for the whole app lifetime (they own long-lived HTTP
/// clients and in-memory caches); blocs resolve them from here instead of
/// constructing (and disposing) their own per navigation.
void configureDependencies() {
  // Core infrastructure.
  getIt.registerLazySingleton<http.Client>(() => http.Client());
  getIt.registerLazySingleton<YoutubeHttp>(
    () => YoutubeHttp(client: getIt<http.Client>()),
  );
  getIt.registerLazySingleton<ResponseCache>(() => ResponseCache());

  // Remote repositories.
  getIt.registerLazySingleton<SearchRepository>(
    () => InnertubeSearchRepository(
      http: getIt<YoutubeHttp>(),
      cache: getIt<ResponseCache>(),
    ),
  );
  getIt.registerLazySingleton<ChannelRepository>(
    () => InnertubeChannelRepository(
      http: getIt<YoutubeHttp>(),
      cache: getIt<ResponseCache>(),
    ),
  );
  getIt.registerLazySingleton<PlaylistRepository>(
    () => YoutubePlaylistRepository(),
  );
  getIt.registerLazySingleton<VideoRepository>(
    () => YoutubeExplodeVideoRepository(),
  );

  // Local stores.
  getIt.registerLazySingleton<SubscriptionRepository>(
    () => HiveSubscriptionRepository(),
  );
  getIt.registerLazySingleton<WatchLaterRepository>(
    () => HiveWatchLaterRepository(),
  );
  getIt.registerLazySingleton<WatchProgressRepository>(
    () => HiveWatchProgressRepository(),
  );
  getIt.registerLazySingleton<SearchHistoryRepository>(
    () => HiveSearchHistoryRepository(),
  );
  getIt.registerLazySingleton<PlayerSettingsRepository>(
    () => HivePlayerSettingsRepository(),
  );

  // Use cases.
  getIt.registerLazySingleton<ResolveSubscription>(
    () => ResolveSubscription(getIt<VideoRepository>()),
  );

  // Playback.
  getIt.registerLazySingleton<PlaybackSession>(
    () => PlaybackSession(
      settings: getIt<PlayerSettingsRepository>(),
      progress: getIt<WatchProgressRepository>(),
    ),
  );

  // Download pipeline.
  getIt.registerLazySingleton<StreamUrlResolver>(
    () => YoutubeExplodeStreamResolver(),
  );
  getIt.registerLazySingleton<DownloadService>(
    () => DownloadService(urlResolver: getIt<StreamUrlResolver>()),
  );
}
