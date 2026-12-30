import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/pricing/arabic_search.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/products/data/models/products_page_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';

/// `GET /products` filtering on the device: the fake repo and the offline
/// cache use it; Laravel applies the same rules (docs/api_contract.md).
///
/// Inactive products never match. `search` matches every word in the name,
/// product code, manufacturer and recognition texts (Arabic folded), or
/// the barcode (exact or prefix; its units' barcodes too). `category_id` of
/// a main category includes its subcategories.
/// `manufacturer` is exact (case ignored). `low_stock` keeps products the
/// server marks low, and products that are out.
bool matchesProductsQuery(ProductModel p, ProductsQueryRequest q) {
  if (!p.isActive) return false;
  if (q.categoryId case final id?
      when p.category.id != id && p.category.parent?.id != id) {
    return false;
  }
  if (q.manufacturer case final m? when m.trim().isNotEmpty) {
    if (p.manufacturer?.trim().toLowerCase() != m.trim().toLowerCase()) {
      return false;
    }
  }
  if (q.lowStock && !(p.isLowStock || p.stockQuantity <= 0)) return false;
  final text = normalizeArabic(q.search ?? '');
  if (text.isEmpty) return true;
  if (p.barcode case final code? when code.startsWith(text)) return true;
  if (p.units.any((u) => u.barcode?.startsWith(text) ?? false)) return true;
  return matchesSearch(
    [p.name, p.productCode, ?p.manufacturer, ...p.recognitionTexts].join(' '),
    text,
  );
}

/// Page `q.page` of [products] matching [q], `q.perPage ?? defaultPerPage`
/// per page, in the order given.
ProductsPageModel searchProducts(
  Iterable<ProductModel> products,
  ProductsQueryRequest q, {
  int defaultPerPage = 15,
  DateTime? cachedAt,
}) {
  final perPage = q.perPage ?? defaultPerPage;
  final matches = products.where((p) => matchesProductsQuery(p, q)).toList();
  final start = (q.page - 1) * perPage;
  final lastPage = matches.isEmpty
      ? 1
      : (matches.length + perPage - 1) ~/ perPage;
  return ProductsPageModel(
    items: matches.skip(start).take(perPage).toList(),
    pagination: Pagination(
      currentPage: q.page,
      lastPage: lastPage,
      perPage: perPage,
      total: matches.length,
    ),
    cachedAt: cachedAt,
  );
}

/// The product whose barcode or product code is [code] (case ignored for
/// the product code), active or not. A unit's barcode marks that unit as
/// `matchedUnit`.
ProductModel? productWithCode(Iterable<ProductModel> products, String code) {
  final wanted = code.trim();
  if (wanted.isEmpty) return null;
  ProductUnitModel? unitOf(ProductModel p) =>
      p.units.where((u) => u.barcode == wanted).firstOrNull;
  final found = products
      .where(
        (p) =>
            p.barcode == wanted ||
            unitOf(p) != null ||
            p.productCode.toLowerCase() == wanted.toLowerCase(),
      )
      .firstOrNull;
  return found?.matching(unitOf(found)?.id);
}

/// The manufacturers of [products], sorted, without blanks or repeats.
List<String> manufacturersOf(Iterable<ProductModel> products) {
  final names = <String>{
    for (final p in products)
      if (p.manufacturer?.trim() case final m? when m.isNotEmpty) m,
  }.toList()..sort();
  return names;
}

/// The type-ahead on the device: the first [limit] active products
/// matching [text] (same rules as `GET /products?search=`), as known hits.
ProductHitsModel hitsFromCatalog(
  Iterable<ProductModel> products,
  String text,
  int limit, {
  DateTime? cachedAt,
}) {
  final page = searchProducts(
    products,
    ProductsQueryRequest(search: text, perPage: limit),
  );
  return ProductHitsModel([
    for (final p in page.items) KnownProductHit(p),
  ], cachedAt: cachedAt);
}
