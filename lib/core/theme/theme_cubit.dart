import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit() : super(_initialTheme());

  static const String boxName = 'app_settings';
  static const String _keyThemeMode = 'theme_mode';

  static ThemeMode _initialTheme() {
    try {
      if (Hive.isBoxOpen(boxName)) {
        final box = Hive.box(boxName);
        final val = box.get(_keyThemeMode) as String?;
        return _fromString(val);
      }
    } catch (_) {}
    return ThemeMode.system;
  }

  static ThemeMode _fromString(String? val) {
    return switch (val) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static String _toString(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    emit(mode);
    try {
      if (Hive.isBoxOpen(boxName)) {
        final box = Hive.box(boxName);
        await box.put(_keyThemeMode, _toString(mode));
      }
    } catch (_) {}
  }
}
