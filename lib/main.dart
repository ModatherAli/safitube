import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import 'core/di/injector.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'data/downloads/download_background.dart';
import 'data/downloads/download_store.dart';
import 'data/stores/hive_player_settings_repository.dart';
import 'data/stores/hive_search_history_repository.dart';
import 'features/channels/bloc/saved_channels_bloc.dart';
import 'features/channels/bloc/saved_channels_event.dart';
import 'features/downloads/bloc/downloads_bloc.dart';
import 'features/downloads/bloc/downloads_event.dart';
import 'features/library/bloc/watch_later_bloc.dart';
import 'features/library/bloc/watch_later_event.dart';
import 'features/library/bloc/watch_progress_bloc.dart';
import 'features/library/bloc/watch_progress_event.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox<Map>('saved_channels');
  await Hive.openBox<Map>(DownloadStore.boxName);
  await Hive.openBox<List>(HiveSearchHistoryRepository.boxName);
  await Hive.openBox(ThemeCubit.boxName);
  await Hive.openBox(HivePlayerSettingsRepository.boxName);
  await Hive.openBox('saved_videos');
  await Hive.openBox('watch_progress');
  await DownloadBackground.ensureInitialized();

  configureDependencies();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => SavedChannelsBloc(
            repository: getIt(),
            resolveSubscription: getIt(),
          )..add(const SavedChannelsLoadRequested()),
        ),
        BlocProvider(
          create: (context) =>
              DownloadsBloc(service: getIt())..add(const DownloadsLoadRequested()),
        ),
        BlocProvider(
          create: (context) => WatchLaterBloc(repository: getIt())
            ..add(const WatchLaterLoadRequested()),
        ),
        BlocProvider(
          create: (context) =>
              WatchProgressBloc(repository: getIt())
                ..add(const WatchProgressLoadRequested()),
        ),
        BlocProvider(create: (context) => ThemeCubit()),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, themeMode) {
          return MaterialApp.router(
            title: 'SafiTube',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            routerConfig: appRouter,
          );
        },
      ),
    );
  }
}
