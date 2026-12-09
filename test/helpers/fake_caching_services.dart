import 'package:dental_warehouse/core/constants/server/caching_services.dart';

/// In-memory stand-in for [CachingServices] in widget tests, where opening
/// a real Hive box would need real I/O. `test/core/constants/server/
/// caching_services_test.dart` covers the real one against Hive.
final class FakeCachingServices implements CachingServices {
  new([Map<String, Object?>? values]) : values = {...?values};

  final Map<String, Object?> values;

  @override
  String? getString(String key) {
    final value = values[key];
    return value is String ? value : null;
  }

  @override
  Future<void> putString(String key, String value) async => values[key] = value;

  @override
  int? getInt(String key) {
    final value = values[key];
    return value is int ? value : null;
  }

  @override
  Future<void> putInt(String key, int value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);

  @override
  Future<void> clear() async => values.clear();
}
