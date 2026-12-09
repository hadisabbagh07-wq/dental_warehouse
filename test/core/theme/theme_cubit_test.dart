import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_caching_services.dart';

void main() {
  test('defaults to System', () {
    expect(ThemeCubit(FakeCachingServices()).state, ThemeMode.system);
  });

  test('restores the saved mode on restart', () {
    final cache = FakeCachingServices({KKeys.themeMode: 'light'});
    expect(ThemeCubit(cache).state, ThemeMode.light);
  });

  test('ignores an unknown saved value', () {
    final cache = FakeCachingServices({KKeys.themeMode: 'sepia'});
    expect(ThemeCubit(cache).state, ThemeMode.system);
  });

  final cache = FakeCachingServices();
  blocTest<ThemeCubit, ThemeMode>(
    'selecting a mode emits it and persists it',
    build: () => ThemeCubit(cache),
    act: (cubit) async {
      await cubit.select(ThemeMode.dark);
      await cubit.select(ThemeMode.light);
    },
    expect: () => [ThemeMode.dark, ThemeMode.light],
    verify: (_) => expect(cache.values[KKeys.themeMode], 'light'),
  );

  for (final mode in ThemeMode.values) {
    blocTest<ThemeCubit, ThemeMode>(
      'round-trips ${mode.name} through the cache',
      build: () => ThemeCubit(FakeCachingServices()),
      act: (cubit) => cubit.select(mode),
      verify: (cubit) => expect(
        ThemeCubit(FakeCachingServices({KKeys.themeMode: mode.name})).state,
        mode,
      ),
    );
  }
}
