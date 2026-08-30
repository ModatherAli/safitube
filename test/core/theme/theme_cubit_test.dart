import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/core/theme/theme_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeCubit', () {
    test('initial state defaults to ThemeMode.system', () {
      final cubit = ThemeCubit();
      expect(cubit.state, equals(ThemeMode.system));
    });

    test('setThemeMode emits new mode', () async {
      final cubit = ThemeCubit();
      await cubit.setThemeMode(ThemeMode.dark);
      expect(cubit.state, equals(ThemeMode.dark));

      await cubit.setThemeMode(ThemeMode.light);
      expect(cubit.state, equals(ThemeMode.light));
    });
  });
}
