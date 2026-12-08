import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the user's theme choice on this device.
abstract interface class ThemeModeStore {
  ThemeMode? read();
  Future<void> write(ThemeMode mode);
}

final class SharedPreferencesThemeModeStore implements ThemeModeStore {
  new(this._prefs);

  static const _key = 'theme_mode';
  final SharedPreferences _prefs;

  @override
  ThemeMode? read() {
    final name = _prefs.getString(_key);
    for (final mode in ThemeMode.values) {
      if (mode.name == name) return mode;
    }
    return null;
  }

  @override
  Future<void> write(ThemeMode mode) => _prefs.setString(_key, mode.name);
}

final class InMemoryThemeModeStore implements ThemeModeStore {
  new([this._mode]);

  ThemeMode? _mode;

  @override
  ThemeMode? read() => _mode;

  @override
  Future<void> write(ThemeMode mode) async => _mode = mode;
}
