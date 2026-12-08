import 'package:dental_warehouse/core/design_system/theme/theme_mode_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'theme_mode_controller.g.dart';

/// Overridden in `bootstrap` with the device store, and in tests.
@Riverpod(keepAlive: true)
ThemeModeStore themeModeStore(Ref ref) => InMemoryThemeModeStore();

/// System / Light / Dark, persisted per device. Defaults to System.
@Riverpod(keepAlive: true)
class ThemeModeController extends _$ThemeModeController {
  @override
  ThemeMode build() =>
      ref.watch(themeModeStoreProvider).read() ?? ThemeMode.system;

  Future<void> select(ThemeMode mode) async {
    state = mode;
    await ref.read(themeModeStoreProvider).write(mode);
  }
}
