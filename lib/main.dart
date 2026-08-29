import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import 'app_shell.dart';
import 'features/channels/bloc/saved_channels_bloc.dart';
import 'features/channels/bloc/saved_channels_event.dart';
import 'features/channels/data/saved_channels_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox<Map>('saved_channels');

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          SavedChannelsBloc(repository: HiveSavedChannelsRepository())
            ..add(const SavedChannelsLoadRequested()),
      child: MaterialApp(
        title: 'SafiTube',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
          useMaterial3: true,
        ),
        home: const AppShell(),
      ),
    );
  }
}
