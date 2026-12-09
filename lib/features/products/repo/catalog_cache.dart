import 'dart:convert';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_response_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_response_model.dart';

/// The catalog on the device (Hive), for fast offline viewing and search.
///
/// Every product seen online is kept, newest data winning. **Wholesale
/// (cost) prices are never stored**: another user may sign in on this
/// device. Unreadable data counts as "no cache", never a crash.
final class CatalogCache {
  new(this._cache, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final CachingServices _cache;
  final DateTime Function() _clock;

  Future<void> saveProducts(Iterable<ProductModel> products) async {
    final byId = {
      for (final p in cachedProducts()?.products ?? const <ProductModel>[])
        p.id: p,
    };
    for (final p in products) {
      byId[p.id] = p.copyWith(prices: p.prices.withoutWholesale());
    }
    await _cache.putString(
      KKeys.catalogProducts,
      jsonEncode({
        'saved_at': _clock().toUtc().toIso8601String(),
        'products': [
          for (final p in byId.values)
            ProductResponseModel.fromProduct(p).toJson(),
        ],
      }),
    );
  }

  ({List<ProductModel> products, DateTime savedAt})? cachedProducts() {
    final read = _read(KKeys.catalogProducts, (json) {
      final list = json['products']! as List<Object?>;
      return [
        for (final row in list)
          ProductResponseModel.fromJson(row! as Map<String, Object?>)
              .toProduct(),
      ];
    });
    return read == null ? null : (products: read.$1, savedAt: read.$2);
  }

  Future<void> saveFilters(CatalogFiltersModel filters) => _cache.putString(
    KKeys.catalogFilters,
    jsonEncode({
      'saved_at': _clock().toUtc().toIso8601String(),
      'filters': CatalogFiltersResponseModel.fromFilters(filters).toJson(),
    }),
  );

  CatalogFiltersModel? cachedFilters() {
    final read = _read(
      KKeys.catalogFilters,
      (json) => CatalogFiltersResponseModel.fromJson(
        json['filters']! as Map<String, Object?>,
      ).toFilters(),
    );
    return read?.$1.copyWith(cachedAt: read.$2);
  }

  (T, DateTime)? _read<T>(String key, T Function(Map<String, Object?>) parse) {
    final raw = _cache.getString(key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      final savedAt = DateTime.parse(json['saved_at']! as String);
      return (parse(json), savedAt);
      // Anything wrong with stored data means "no cache".
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      return null;
    }
  }
}
