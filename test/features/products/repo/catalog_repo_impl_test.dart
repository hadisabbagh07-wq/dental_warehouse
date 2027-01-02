import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/repo/catalog_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/dio_for.dart';
import '../../../helpers/fake_adapter.dart';
import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/product_json.dart';
import 'fake_laravel_catalog.dart';

void main() {
  late FakeLaravelCatalog server;
  late FakeCachingServices store;
  late CatalogRepoImpl repo;
  final savedAt = DateTime.utc(2026, 12, 13, 9);

  CatalogRepoImpl over(FakeAdapter adapter) => CatalogRepoImpl(
    CatalogWebServices(dioFor(adapter)),
    ProductsCache(FakeCachingServices()),
  );

  setUp(() {
    server = FakeLaravelCatalog(cost: true);
    store = FakeCachingServices();
    repo = CatalogRepoImpl(
      CatalogWebServices(dioFor(server)),
      ProductsCache(store, clock: () => savedAt),
    );
  });

  test('sends the query as the contract says', () async {
    await repo.products(
      const ProductsQueryRequest(
        search: 'فوجي',
        categoryId: 3,
        manufacturer: 'GC',
        lowStock: true,
        page: 2,
        perPage: 30,
      ),
    );
    expect(server.requests.single.uri.path, '/products');
    expect(server.requests.single.uri.queryParameters, {
      'search': 'فوجي',
      'category_id': '3',
      'manufacturer': 'GC',
      'low_stock': '1',
      'page': '2',
      'per_page': '30',
    });

    await repo.products(const ProductsQueryRequest());
    expect(server.requests.last.uri.queryParameters, {'page': '1'});
  });

  test('a code goes as one URL-encoded path segment', () async {
    await repo.byCode(' MED/1 2 ');
    expect(
      server.requests.single.uri.toString(),
      endsWith('/products/barcode/MED%2F1%202'),
    );
  });

  test(
    'one unreadable product is left out, counted and logged by field',
    () async {
      final bad = productJson(2)
        ..['prices'] = {
          'doctor': {'usd': 9.99, 'syp': 1330},
        };
      final log = <String>[];
      final cache = ProductsCache(FakeCachingServices());
      final reader = CatalogRepoImpl(
        CatalogWebServices(
          dioFor(
            FakeAdapter(
              body: productsPageJson([productJson(1), bad, productJson(3)]),
            ),
          ),
        ),
        cache,
        log: log.add,
      );
      final page = (await reader.products(const ProductsQueryRequest()))
          .dataOrNull!;
      expect([for (final p in page.items) p.id], [1, 3]);
      expect(page.unreadable, 1);
      expect(log, ['GET /products items[1].prices.first: missing']);
      expect(cache.cachedProducts()!.products, hasLength(2));
    },
  );

  test('price names from the server are read and kept offline', () async {
    final cache = ProductsCache(FakeCachingServices());
    final json = productJson(1)
      ..['category'] = {
        'id': 9,
        'key': null,
        'name': 'حشوات',
        'first_price_label': null,
        'second_price_label': 'معهد',
        'parent': {
          'id': 3,
          'key': 'dental',
          'name': 'أسنان',
          'first_price_label': 'عيادة',
        },
      };
    const names = ServerPriceNames(
      set: PriceLabelSet.doctorStudent,
      first: 'عيادة',
      second: 'معهد',
    );
    final online = await CatalogRepoImpl(
      CatalogWebServices(dioFor(FakeAdapter(body: productsPageJson([json])))),
      cache,
    ).products(const ProductsQueryRequest());
    expect(online.dataOrNull!.items.single.priceLabels, names);
    expect(cache.cachedProducts()!.products.single.priceLabels, names);
  });

  test('a page with no readable product is an error', () async {
    final result = await over(
      FakeAdapter(
        body: productsPageJson([productJson(1)..['category'] = null]),
      ),
    ).products(const ProductsQueryRequest());
    expect(result.errorOrNull?.type, ApiErrorType.unknown);
  });

  test('the collection examples parse', () async {
    final list = over(
      FakeAdapter(
        body: apiResponse('04_products_stock/list_products__success_200'),
      ),
    );
    final page = (await list.products(const ProductsQueryRequest()))
        .dataOrNull!;
    expect(page.items.first.productCode, 'MED-005');
    expect(page.items.first.category.key, 'human');
    expect(page.items.first.category.parent, isNull);
    expect(page.pagination.perPage, 15);

    for (final name in [
      '04_products_stock/show_product__success_200',
      '04_products_stock/show_product__worker_no_cost_price_200',
    ]) {
      final p = (await over(FakeAdapter(body: apiResponse(name))).product(4))
          .dataOrNull!;
      // The super admin example sends cost too: never a field of ours.
      expect(p.prices.toJson().keys, ['first', 'second'], reason: name);
    }

    final byCode = (await over(
      FakeAdapter(
        body: apiResponse(
          '06_product_lookup_search_barcode_code_photo/'
          'by_barcode_or_product_code__success_200',
        ),
      ),
    ).byCode('MED-001')).dataOrNull!;
    expect(byCode.productCode, 'MED-001');

    final missing = (await over(
      FakeAdapter(
        status: 404,
        body: apiResponse('04_products_stock/show_product__not_found_404'),
      ),
    ).product(4)).errorOrNull!;
    expect(missing.type, ApiErrorType.notFound);
    expect(missing.code, ApiCodes.productNotFound);
    expect(missing.message, 'المنتج غير موجود.');

    final tree = (await over(
      FakeAdapter(
        body: apiResponse('03_categories/categories_tree__success_200'),
      ),
    ).categories()).dataOrNull!;
    expect(tree.first.name, 'بشري');
    expect(tree.first.key, 'human');
    expect(tree, hasLength(3));
  });

  test('the cache never holds a cost price', () async {
    await repo.products(const ProductsQueryRequest(perPage: 100));
    await repo.product(1);
    final raw = store.values[KKeys.productsCache]! as String;
    expect(raw, isNot(contains('cost')));
    expect(raw, contains('"product_code":"CMP-101"'));
  });

  test('type-ahead: q, limit and price tier; blank sends nothing', () async {
    await repo.search(' CMP-101 ', limit: 8, tier: PriceTier.second);
    expect(server.requests.single.uri.path, '/products/search');
    expect(server.requests.single.uri.queryParameters, {
      'q': 'CMP-101',
      'limit': '8',
      'price_tier': 'second',
    });
    await repo.search('   ');
    expect(server.requests, hasLength(1));
  });

  test('type-ahead offline: the cached catalog answers, in full', () async {
    await repo.products(const ProductsQueryRequest(perPage: 100));
    server.offline = true;
    final hits = (await repo.search('باراسيتامول')).dataOrNull!;
    expect(hits.cachedAt, savedAt);
    expect(hits.hits.single, isA<KnownProductHit>());
    expect(hits.hits.single.id, 61);
  });

  test('type-ahead offline with nothing cached: a network error', () async {
    server.offline = true;
    expect((await repo.search('CMP')).errorOrNull?.type, ApiErrorType.network);
  });

  test('offline: the products and categories seen online answer', () async {
    await repo.products(const ProductsQueryRequest(perPage: 100));
    await repo.categories();
    server.offline = true;
    final page = (await repo.products(
      const ProductsQueryRequest(search: 'باراسيتامول'),
    )).dataOrNull!;
    expect(page.cachedAt, savedAt);
    expect(page.items.map((p) => p.id), [61]);
    expect((await repo.product(63)).dataOrNull?.productCode, 'MED-004');
    expect((await repo.byCode('MED-005')).dataOrNull?.id, 64);
    expect(
      (await repo.product(68)).errorOrNull?.code,
      ApiCodes.productNotFound,
      reason: 'inactive stays hidden offline',
    );
    expect(
      (await repo.product(999)).errorOrNull?.type,
      ApiErrorType.network,
      reason: 'a product never seen is not invented',
    );
    final tree = (await repo.categories()).dataOrNull!;
    expect(tree, fakeCategoryTree, reason: 'with the subcategories');
    final antibiotics = await repo.products(
      const ProductsQueryRequest(categoryId: 202),
    );
    expect(antibiotics.dataOrNull!.items.map((p) => p.category.id).toSet(), {
      202,
    }, reason: 'a subcategory filters the cached catalog');
    expect(await repo.manufacturers(), contains('Unipharma'));
  });

  test('a server error is returned as it is, not from the cache', () async {
    await repo.products(const ProductsQueryRequest());
    server.failWith = 500;
    expect(
      (await repo.products(const ProductsQueryRequest())).errorOrNull?.type,
      ApiErrorType.server,
    );
  });

  test('bad product data is an unknown error, never a crash', () async {
    final body = apiResponse('04_products_stock/show_product__success_200');
    final data = {...body['data']! as Map<String, Object?>, 'name': '  '};
    expect(
      (await over(FakeAdapter(body: {...body, 'data': data})).product(4))
          .errorOrNull
          ?.type,
      ApiErrorType.unknown,
    );
    final noPrices = {...data, 'name': 'x', 'prices': null};
    expect(
      (await over(FakeAdapter(body: {...body, 'data': noPrices})).product(4))
          .errorOrNull
          ?.type,
      ApiErrorType.unknown,
    );
  });

  test('a stored cache that cannot be read counts as none', () async {
    store.values[KKeys.productsCache] = '{"saved_at": "x"}';
    expect(ProductsCache(store).cachedProducts(), isNull);
    expect(await repo.manufacturers(), isEmpty);
  });
}
