import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/products_search.dart';
import 'package:flutter_test/flutter_test.dart';

ProductModel _byId(int id) => fakeCatalog.firstWhere((p) => p.id == id);

void main() {
  test('the request leaves empty values out of the query', () {
    expect(const ProductsQueryRequest().toJson(), {'page': 1});
    expect(
      const ProductsQueryRequest(
        search: 'x',
        categoryId: 2,
        manufacturer: 'GC',
        lowStock: true,
        page: 3,
        perPage: 50,
      ).toJson(),
      {
        'search': 'x',
        'category_id': 2,
        'manufacturer': 'GC',
        'low_stock': 1,
        'page': 3,
        'per_page': 50,
      },
    );
    expect(
      ProductsQueryRequest.fromJson(const {'low_stock': '1', 'page': 1}),
      const ProductsQueryRequest(lowStock: true),
    );
  });

  test('search folds Arabic letters and matches a barcode prefix', () {
    final p = _byId(63); // أموكسيسيلين
    expect(
      matchesProductsQuery(
        p,
        const ProductsQueryRequest(search: 'اموكسيسيلين'),
      ),
      isTrue,
    );
    expect(
      matchesProductsQuery(
        p,
        const ProductsQueryRequest(search: '629100000063'),
      ),
      isTrue,
    );
    expect(
      matchesProductsQuery(
        p,
        const ProductsQueryRequest(search: 'باراسيتامول'),
      ),
      isFalse,
    );
  });

  test('search finds a recognition text; the name stays the name', () {
    final p = ProductModel.fromJson({
      ..._byId(63).toJson(),
      'recognition_texts': const ['Amoxil 500', '7018A2'],
    });
    bool found(String text) =>
        matchesProductsQuery(p, ProductsQueryRequest(search: text));
    expect(found('amoxil'), isTrue);
    expect(found('7018a2'), isTrue);
    expect(found('أموكسيسيلين 7018'), isTrue);
    expect(found('7018b'), isFalse);
    expect(hitsFromCatalog([p], 'amoxil', 5).hits.single.name, p.name);
  });

  test('inactive products never match', () {
    expect(
      matchesProductsQuery(_byId(68), const ProductsQueryRequest()),
      isFalse,
    );
  });

  test('pages: last page, total and an empty result', () {
    final page = searchProducts(
      fakeCatalog,
      const ProductsQueryRequest(page: 5),
    );
    expect(page.pagination.total, 67);
    expect(page.pagination.lastPage, 5);
    expect(page.items, hasLength(7));
    expect(page.hasMore, isFalse);
    final none = searchProducts(
      fakeCatalog,
      const ProductsQueryRequest(search: 'لا شيء هنا'),
    );
    expect(none.items, isEmpty);
    expect(none.pagination.lastPage, 1);
  });

  test('a code matches the barcode or the product code, case ignored', () {
    expect(productWithCode(fakeCatalog, 'med-004')?.id, 63);
    expect(productWithCode(fakeCatalog, '6291000000617')?.id, 61);
    expect(productWithCode(fakeCatalog, ' '), isNull);
  });

  test('manufacturers are sorted and unique', () {
    final names = manufacturersOf(fakeCatalog);
    expect(names, [...names.toSet()]);
    expect(names, [...names]..sort());
    expect(names, containsAll(['3M', 'GSK', 'Unipharma']));
  });

  test('the fake catalog keeps the rules the filters rely on', () {
    final ids = fakeCatalog.map((p) => p.id).toList();
    final codes = fakeCatalog.map((p) => p.productCode).toList();
    final barcodes = [for (final p in fakeCatalog) ?p.barcode];
    expect(ids.toSet(), hasLength(ids.length));
    expect(codes.toSet(), hasLength(codes.length));
    expect(barcodes.toSet(), hasLength(barcodes.length));
    expect(fakeCatalog.where((p) => !p.isActive), hasLength(2));
    expect(fakeCatalog.where((p) => p.barcode == null), isNotEmpty);
    expect(fakeCatalog.where((p) => p.stockQuantity <= 0), isNotEmpty);
    expect(fakeCatalog.where((p) => p.isLowStock), isNotEmpty);
    for (final main in fakeCategoryTree) {
      for (final sub in main.subcategories) {
        expect(sub.productsCount, greaterThan(0), reason: sub.name);
      }
    }
  });
}
