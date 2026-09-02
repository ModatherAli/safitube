import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import 'app_shell.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'features/channels/bloc/saved_channels_bloc.dart';
import 'features/channels/bloc/saved_channels_event.dart';
import 'features/channels/data/saved_channels_repository.dart';
import 'features/downloads/bloc/downloads_bloc.dart';
import 'features/downloads/bloc/downloads_event.dart';
import 'features/downloads/data/download_background.dart';
import 'features/downloads/data/download_service.dart';
import 'features/downloads/data/download_store.dart';
import 'features/downloads/data/stream_url_resolver.dart';
import 'features/home/data/search_history_store.dart';
import 'features/player/data/player_settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox<Map>('saved_channels');
  await Hive.openBox<List>(SearchHistoryStore.boxName);
  await Hive.openBox(ThemeCubit.boxName);
  await Hive.openBox(PlayerSettingsStore.boxName);
  await Hive.openBox<Map>(DownloadStore.boxName);
  await DownloadBackground.ensureInitialized();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) =>
              SavedChannelsBloc(repository: HiveSavedChannelsRepository())
                ..add(const SavedChannelsLoadRequested()),
        ),
        BlocProvider(
          create: (context) => DownloadsBloc(
            service: DownloadService(urlResolver: YoutubeExplodeStreamResolver()),
          )..add(const DownloadsLoadRequested()),
        ),
        BlocProvider(create: (context) => ThemeCubit()),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, themeMode) {
          return MaterialApp(
            title: 'SafiTube',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            home: const AppShell(),
          );
        },
      ),
    );
  }
}
