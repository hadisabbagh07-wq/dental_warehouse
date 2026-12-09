import 'package:hive_ce/hive_ce.dart';

/// Typed wrapper over the app's one Hive box (CLAUDE.md v2 section 3).
///
/// Holds device settings now (theme mode) and the product catalog and
/// exchange rate later. Keys live in `KKeys`. Never the auth token.
class CachingServices {
  new(this._box);

  final Box<Object?> _box;

  /// Initialises Hive in [directory] (the app documents folder from
  /// `path_provider`; a temp folder in tests) and opens the box. This is
  /// all `hive_ce_flutter` would add, without its Material import.
  static Future<CachingServices> open({
    required String directory,
    required String boxName,
  }) async {
    Hive.init(directory);
    return CachingServices(await Hive.openBox<Object?>(boxName));
  }

  String? getString(String key) {
    final value = _box.get(key);
    return value is String ? value : null;
  }

  Future<void> putString(String key, String value) => _box.put(key, value);

  int? getInt(String key) {
    final value = _box.get(key);
    return value is int ? value : null;
  }

  Future<void> putInt(String key, int value) => _box.put(key, value);

  Future<void> remove(String key) => _box.delete(key);

  /// Wipes the cache (for example on sign-out, once the catalog is cached).
  Future<void> clear() => _box.clear();
}
