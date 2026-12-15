import 'dart:convert';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';

/// The Laravel catalog on the device (Hive), for fast search and offline
/// viewing (CLAUDE.md section 5).
///
/// Every product seen online is kept, newest data winning. No cost price
/// can be stored: `ProductPricesModel` has no cost field. Unreadable data
/// counts as "no cache", never a crash.
final class ProductsCache {
  new(this._cache, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final CachingServices _cache;
  final DateTime Function() _clock;

  Future<void> saveProducts(Iterable<ProductModel> products) async {
    final byId = {
      for (final p in cachedProducts()?.products ?? const <ProductModel>[])
        p.id: p,
      for (final p in products) p.id: p,
    };
    await _write(KKeys.productsCache, 'products', [
      for (final p in byId.values) p.toJson(),
    ]);
  }

  ({List<ProductModel> products, DateTime savedAt})? cachedProducts() {
    final read = _read(
      KKeys.productsCache,
      (rows) => [
        for (final row in rows)
          ProductModel.fromJson(row! as Map<String, Object?>)..validate(),
      ],
    );
    return read == null ? null : (products: read.$1, savedAt: read.$2);
  }

  Future<void> saveCategories(List<CategoryTreeModel> tree) => _write(
    KKeys.categoryTreeCache,
    'categories',
    [for (final c in tree) c.toJson()],
  );

  List<CategoryTreeModel>? cachedCategories() => _read(
    KKeys.categoryTreeCache,
    (rows) => [
      for (final row in rows)
        CategoryTreeModel.fromJson(row! as Map<String, Object?>),
    ],
  )?.$1;

  Future<void> _write(String key, String field, List<Object?> rows) =>
      _cache.putString(
        key,
        jsonEncode({
          'saved_at': _clock().toUtc().toIso8601String(),
          field: rows,
        }),
      );

  (T, DateTime)? _read<T>(String key, T Function(List<Object?>) parse) {
    final raw = _cache.getString(key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      final savedAt = DateTime.parse(json['saved_at']! as String);
      final rows =
          json.entries.firstWhere((e) => e.key != 'saved_at').value!
              as List<Object?>;
      return (parse(rows), savedAt);
      // Anything wrong with stored data means "no cache".
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      return null;
    }
  }
}
