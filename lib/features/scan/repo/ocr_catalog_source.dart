import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/ocr_matcher.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';

/// What the on-device text matcher compares a photo's text with.
abstract interface class OcrCatalogSource {
  Future<List<OcrCatalogEntry>> entries();
}

/// The catalog kept on this device (every product seen online), with
/// its manufacturers. Works offline. Products never seen on this device
/// are not in it; the server's identification covers them when online.
final class CachedOcrCatalog implements OcrCatalogSource {
  const new(this._cache);

  final ProductsCache _cache;

  @override
  Future<List<OcrCatalogEntry>> entries() async => [
    for (final p in _cache.cachedProducts()?.products ?? const <ProductModel>[])
      if (p.isActive) ocrEntryOf(p),
  ];
}

OcrCatalogEntry ocrEntryOf(ProductModel product) => OcrCatalogEntry(
  productId: product.id,
  name: product.name,
  sku: product.productCode,
  brand: product.manufacturer,
  texts: product.recognitionTexts,
);
