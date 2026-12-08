import 'package:dental_warehouse/core/design_system/theme/theme_mode_controller.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_mode_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  ProviderContainer containerWith(ThemeModeStore store) {
    final container = ProviderContainer(
      overrides: [themeModeStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('defaults to System', () {
    final container = containerWith(InMemoryThemeModeStore());
    expect(container.read(themeModeControllerProvider), ThemeMode.system);
  });

  test('selecting a mode updates state and persists it', () async {
    final store = InMemoryThemeModeStore();
    final container = containerWith(store);
    await container
        .read(themeModeControllerProvider.notifier)
        .select(ThemeMode.dark);
    expect(container.read(themeModeControllerProvider), ThemeMode.dark);
    expect(store.read(), ThemeMode.dark);
  });

  test('restores the saved mode on restart', () {
    final container = containerWith(InMemoryThemeModeStore(ThemeMode.light));
    expect(container.read(themeModeControllerProvider), ThemeMode.light);
  });

  test('default store provider is in-memory', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      container.read(themeModeStoreProvider),
      isA<InMemoryThemeModeStore>(),
    );
  });

  group('SharedPreferencesThemeModeStore', () {
    test('round-trips every mode', () async {
      SharedPreferences.setMockInitialValues({});
      final store = SharedPreferencesThemeModeStore(
        await SharedPreferences.getInstance(),
      );
      expect(store.read(), isNull);
      for (final mode in ThemeMode.values) {
        await store.write(mode);
        expect(store.read(), mode);
      }
    });

    test('ignores an unknown saved value', () async {
      SharedPreferences.setMockInitialValues({'theme_mode': 'sepia'});
      final store = SharedPreferencesThemeModeStore(
        await SharedPreferences.getInstance(),
      );
      expect(store.read(), isNull);
    });
  });
}
