import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/catalog_cache.dart';
import 'package:dental_warehouse/features/products/repo/products_repo_impl.dart';
import 'package:dental_warehouse/features/products/web_services/products_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_caching_services.dart';
import 'fake_laravel_products.dart';
import 'products_repo_contract_test.dart' show dioFor;

void main() {
  late FakeLaravelProducts server;
  late FakeCachingServices store;
  late ProductsRepoImpl repo;
  final savedAt = DateTime.utc(2026, 12, 9, 7, 30);

  setUp(() {
    server = FakeLaravelProducts(
      permissions: defaultPermissionsFor(Role.admin),
      pageSize: 100,
    );
    store = FakeCachingServices();
    repo = ProductsRepoImpl(
      ProductsWebServices(dioFor(server)),
      CatalogCache(store, clock: () => savedAt),
    );
  });

  test('sends the query as the contract says', () async {
    await repo.list(
      const CatalogQueryModel(
        text: '  فوجي ',
        categories: {CategoryId(3), CategoryId(1)},
        brands: {BrandId(2)},
        stock: {StockStatus.out, StockStatus.low},
        barcode: BarcodeFilter.none,
        page: 2,
      ),
    );
    final uri = server.requests.single.uri;
    expect(uri.path, '/products');
    expect(uri.queryParametersAll, {
      'q': ['فوجي'],
      'category[]': ['1', '3'],
      'brand[]': ['2'],
      'stock[]': ['low', 'out'],
      'barcode': ['none'],
      'page': ['2'],
    });

    await repo.list(const CatalogQueryModel());
    expect(server.requests.last.uri.queryParametersAll, {
      'page': ['1'],
    });
  });

  test('offline: searches the products seen online, with their age', () async {
    await repo.list(const CatalogQueryModel());
    server.offline = true;
    final page = (await repo.list(const CatalogQueryModel(text: 'فوجي')))
        .dataOrNull!;
    expect(page.cachedAt, savedAt);
    expect(page.products.map((p) => p.id.value), [4, 5]);
    expect(
      (await repo.get(const ProductId(4))).dataOrNull?.name,
      'غلاس أينومر فوجي IX',
    );
    expect(
      (await repo.get(const ProductId(999))).errorOrNull?.type,
      ApiErrorType.network,
      reason: 'a product never seen is not invented',
    );
  });

  test('the device cache never holds a wholesale price', () async {
    final online = (await repo.get(const ProductId(1))).dataOrNull!;
    expect(online.prices.wholesale, isNotNull, reason: 'admin online');
    expect(store.values[KKeys.catalogProducts], isNot(contains('wholesale')));
    server.offline = true;
    final offline = (await repo.get(const ProductId(1))).dataOrNull!;
    expect(offline.prices.wholesale, isNull);
    expect(offline.prices.retail, online.prices.retail);
  });

  test('a server error is returned, not hidden behind the cache', () async {
    await repo.list(const CatalogQueryModel());
    server.failWith = 500;
    expect(
      (await repo.list(const CatalogQueryModel())).errorOrNull?.type,
      ApiErrorType.server,
    );
  });

  test('filters are cached for offline use', () async {
    final online = (await repo.filters()).dataOrNull!;
    server.offline = true;
    final offline = (await repo.filters()).dataOrNull!;
    expect(offline.categories, online.categories);
    expect(offline.brands, online.brands);
    expect(offline.cachedAt, savedAt);
  });

  test('a bad product in the response is an error, never a crash', () async {
    server.patch = {'retail_usd_cents': -1};
    expect(
      (await repo.get(const ProductId(1))).errorOrNull?.type,
      ApiErrorType.unknown,
    );
    server.patch = {'retail_usd_cents': null};
    expect(
      (await repo.list(const CatalogQueryModel())).errorOrNull?.type,
      ApiErrorType.unknown,
      reason: 'missing retail price',
    );
  });

  test('byCode sends the scanned value as the code parameter', () async {
    await repo.byCode(ProductCode.parse('dw-000009'));
    expect(server.requests.last.uri.path, '/products/by-code');
    expect(server.requests.last.uri.queryParameters, {'code': 'DW-000009'});
    await repo.byCode(const OtherProductCode('REF 6020/A'));
    expect(server.requests.last.uri.queryParameters, {'code': 'REF 6020/A'});
  });

  test('byCode offline: finds codes among the products seen', () async {
    await repo.list(const CatalogQueryModel());
    server.offline = true;
    expect(
      (await repo.byCode(ProductCode.parse('DW-000009'))).dataOrNull?.id,
      const ProductId(9),
    );
    expect(
      (await repo.byCode(ProductCode.parse('6291000000006'))).dataOrNull?.id,
      const ProductId(6),
    );
    expect(
      (await repo.byCode(ProductCode.parse('4006381333931'))).errorOrNull?.type,
      ApiErrorType.network,
      reason: 'an unknown code offline is not "not found"',
    );
  });

  test('a bad internal_code is an error, never a crash', () async {
    server.patch = {'internal_code': 'DW-12'};
    expect(
      (await repo.get(const ProductId(1))).errorOrNull?.type,
      ApiErrorType.unknown,
    );
    server.patch = {'internal_code': ' dw-000001 '};
    expect(
      (await repo.get(const ProductId(1))).dataOrNull?.internalCode,
      'DW-000001',
      reason: 'trimmed and upper-cased',
    );
  });

  test('unreadable cached data counts as no cache', () async {
    store.values[KKeys.catalogProducts] = '{not json';
    server.offline = true;
    expect(
      (await repo.list(const CatalogQueryModel())).errorOrNull?.type,
      ApiErrorType.network,
    );
  });
}
