import 'package:dental_warehouse/core/logic/business/pricing/arabic_search.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_page_model.dart';

/// Catalog search on the device: the fake repo and the offline cache use
/// it, and the Laravel search follows the same rules (docs/api_contract.md).
///
/// Text matches the name and SKU (every word, contains, Arabic folded) or
/// the barcode (exact or prefix). Filters combine with AND across kinds and
/// OR within a kind (two categories: products of either).
bool matchesCatalogQuery(ProductModel p, CatalogQueryModel q) {
  if (q.categories.isNotEmpty && !q.categories.contains(p.categoryId)) {
    return false;
  }
  if (q.brands.isNotEmpty && !q.brands.contains(p.brandId)) return false;
  if (q.stock.isNotEmpty && !q.stock.contains(p.stockStatus)) return false;
  final hasBarcode = p.barcode != null;
  switch (q.barcode) {
    case BarcodeFilter.has when !hasBarcode:
    case BarcodeFilter.none when hasBarcode:
      return false;
    case _:
  }
  final text = normalizeArabic(q.text);
  if (text.isEmpty) return true;
  if (p.barcode case final code? when code.startsWith(text)) return true;
  return matchesSearch('${p.name} ${p.sku}', text);
}

/// Page `query.page` of the products matching [query], [pageSize] each.
ProductPageModel searchCatalog(
  Iterable<ProductModel> products,
  CatalogQueryModel query, {
  required int pageSize,
  DateTime? cachedAt,
}) {
  final matches = products.where((p) => matchesCatalogQuery(p, query)).toList();
  final start = (query.page - 1) * pageSize;
  final slice = matches.skip(start).take(pageSize).toList();
  return ProductPageModel(
    products: slice,
    page: query.page,
    hasMore: matches.length > start + slice.length,
    total: matches.length,
    cachedAt: cachedAt,
  );
}
