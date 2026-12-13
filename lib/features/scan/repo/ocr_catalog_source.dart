import 'package:dental_warehouse/core/logic/business/recognition/ocr_matcher.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/catalog_cache.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';

/// What the on-device text matcher compares a photo's text with.
abstract interface class OcrCatalogSource {
  Future<List<OcrCatalogEntry>> entries();
}

/// The catalog kept on this device (every product seen online), with
/// brand names from the cached filters. Works offline. Products never
/// opened on this device are not in it; the server's similarity covers
/// them when online.
final class CachedOcrCatalog implements OcrCatalogSource {
  const new(this._cache);

  final CatalogCache _cache;

  @override
  Future<List<OcrCatalogEntry>> entries() async {
    final brands = {
      for (final b in _cache.cachedFilters()?.brands ?? const <BrandModel>[])
        b.id: b.name,
    };
    return [
      for (final p
          in _cache.cachedProducts()?.products ?? const <ProductModel>[])
        ocrEntryOf(p, brands[p.brandId]),
    ];
  }
}

/// The fake catalog (`USE_FAKE_DATA`).
final class FakeOcrCatalog implements OcrCatalogSource {
  const new();

  @override
  Future<List<OcrCatalogEntry>> entries() async {
    final brands = {for (final b in fakeBrands) b.id: b.name};
    return [for (final p in fakeProducts) ocrEntryOf(p, brands[p.brandId])];
  }
}

OcrCatalogEntry ocrEntryOf(ProductModel product, String? brand) =>
    OcrCatalogEntry(
      productId: product.id.value,
      name: product.name,
      sku: product.sku,
      brand: brand,
    );
