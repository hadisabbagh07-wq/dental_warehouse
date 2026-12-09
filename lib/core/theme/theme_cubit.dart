import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Theme mode (System / Light / Dark), persisted per device in Hive.
///
/// App-wide: a lazy singleton in `setupDI()`, provided at the top of the
/// tree. Its state is a plain [ThemeMode]: there is no loading or failure,
/// since the box is open before `runApp`.
class ThemeCubit extends Cubit<ThemeMode> {
  new(this._cache) : super(_read(_cache));

  final CachingServices _cache;

  static ThemeMode _read(CachingServices cache) {
    final stored = cache.getString(KKeys.themeMode);
    for (final mode in ThemeMode.values) {
      if (mode.name == stored) return mode;
    }
    return ThemeMode.system;
  }

  Future<void> select(ThemeMode mode) async {
    emit(mode);
    await _cache.putString(KKeys.themeMode, mode.name);
  }
}
