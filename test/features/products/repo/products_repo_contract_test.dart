import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/catalog_cache.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo_impl.dart';
import 'package:dental_warehouse/features/products/web_services/products_web_services.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_caching_services.dart';
import 'fake_laravel_products.dart';

typedef Harness = ({
  ProductsReader reader,
  CatalogFiltersRepo filters,
  void Function({required bool offline}) setOffline,
});

typedef Factory = Harness Function(Set<Permission> permissions, int pageSize);

void main() {
  runContract('FakeProductsRepo', (permissions, pageSize) {
    final repo = FakeProductsRepo(
      permissions: () async => permissions,
      latency: Duration.zero,
      pageSize: pageSize,
    );
    return (
      reader: repo,
      filters: repo,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  runContract('ProductsRepoImpl', (permissions, pageSize) {
    final server = FakeLaravelProducts(
      permissions: permissions,
      pageSize: pageSize,
    );
    final repo = ProductsRepoImpl(
      ProductsWebServices(dioFor(server)),
      CatalogCache(FakeCachingServices()),
      pageSize: pageSize,
    );
    return (
      reader: repo,
      filters: repo,
      setOffline: ({required offline}) => server.offline = offline,
    );
  });
}

Dio dioFor(HttpClientAdapter server) => RequestConfiguration.createDio(
  config: AppConfig.resolve(
    flavor: Flavor.dev,
    apiBaseUrl: 'https://api.example.com',
    useFakeData: false,
  ),
  tokens: InMemoryTokenService('1|t'),
  adapter: server,
);

final Set<Permission> worker = defaultPermissionsFor(Role.worker);
final Set<Permission> admin = defaultPermissionsFor(Role.admin);

Future<List<int>> ids(ProductsReader reader, CatalogQueryModel q) async =>
    (await reader.list(q)).dataOrNull!.products.map((p) => p.id.value).toList();

void runContract(String name, Factory create) {
  group('$name contract', () {
    test('a worker never receives a wholesale price', () async {
      final h = create(worker, 100);
      final page = (await h.reader.list(const CatalogQueryModel())).dataOrNull!;
      expect(page.products, hasLength(60));
      expect(page.products.every((p) => p.prices.wholesale == null), isTrue);
      final one = (await h.reader.get(const ProductId(1))).dataOrNull!;
      expect(one.prices.wholesale, isNull);
      expect(one.prices.retail, fakeProducts.first.prices.retail);
    });

    test('an admin receives wholesale', () async {
      final one = (await create(admin, 20).reader.get(const ProductId(1)))
          .dataOrNull!;
      expect(one, fakeProducts.first);
    });

    test('searches name and SKU (contains), barcode (prefix)', () async {
      final r = create(worker, 100).reader;
      Future<List<int>> find(String text) =>
          ids(r, CatalogQueryModel(text: text));
      expect(await find('فوجي'), [4, 5]);
      expect(await find('CMP-101'), [1]);
      expect(await find('cmp-10'), hasLength(9), reason: 'SKU contains');
      expect(await find('6291000000015'), [15], reason: 'exact barcode');
      expect(await find('629100000001'), [10, 11, 12, 15, 16, 17, 18, 19]);
      expect(await find('لا يوجد شيء كهذا'), isEmpty);
    });

    test('Arabic search folds hamza and taa marbuta', () async {
      final r = create(worker, 100).reader;
      expect(
        await ids(r, const CatalogQueryModel(text: 'ابر تخدير')),
        await ids(r, const CatalogQueryModel(text: 'إبر تخدير')),
      );
      expect(await ids(r, const CatalogQueryModel(text: 'ابر تخدير')), [
        41,
        42,
      ]);
      expect(await ids(r, const CatalogQueryModel(text: 'كاربولات تخدير')), [
        39,
        40,
      ]);
    });

    test('filters combine: categories OR, kinds AND', () async {
      final r = create(worker, 100).reader;
      expect(
        await ids(
          r,
          const CatalogQueryModel(categories: {CategoryId(3), CategoryId(4)}),
        ),
        hasLength(13),
      );
      expect(
        await ids(
          r,
          const CatalogQueryModel(
            categories: {CategoryId(1)},
            brands: {BrandId(1)},
          ),
        ),
        [1, 2, 6],
      );
      expect(await ids(r, const CatalogQueryModel(stock: {StockStatus.out})), [
        5,
        16,
        25,
        38,
        46,
      ]);
      expect(
        await ids(r, const CatalogQueryModel(barcode: BarcodeFilter.none)),
        hasLength(12),
      );
      expect(
        await ids(
          r,
          const CatalogQueryModel(
            barcode: BarcodeFilter.has,
            stock: {StockStatus.low},
          ),
        ),
        [2, 10, 22, 28, 37, 40, 55],
      );
    });

    test('pages', () async {
      final r = create(worker, 25).reader;
      final first = (await r.list(const CatalogQueryModel())).dataOrNull!;
      expect(first.products, hasLength(25));
      expect(first.hasMore, isTrue);
      final last = (await r.list(const CatalogQueryModel(page: 3))).dataOrNull!;
      expect(last.products, hasLength(10));
      expect(last.hasMore, isFalse);
      expect(last.products.first.id, const ProductId(51));
      expect(first.total, 60);
      expect(last.total, 60);
    });

    test('total counts every match across pages', () async {
      final r = create(worker, 5).reader;
      final low = (await r.list(
        const CatalogQueryModel(stock: {StockStatus.low}),
      )).dataOrNull!;
      expect(low.products, hasLength(5));
      expect(low.total, 8);
      final none = (await r.list(
        const CatalogQueryModel(text: 'لا يوجد منتج بهذا الاسم'),
      )).dataOrNull!;
      expect(none.total, 0);
    });

    test('an unknown product is notFound', () async {
      final result = await create(worker, 20).reader.get(const ProductId(999));
      expect(result.errorOrNull?.type, ApiErrorType.notFound);
    });

    test('filters lists categories and brands', () async {
      final f = (await create(worker, 20).filters.filters()).dataOrNull!;
      expect(f.categories, fakeCategories);
      expect(f.brands, fakeBrands);
    });

    group('byCode', () {
      Future<ApiResult<ProductModel>> scan(String raw, {Set<Permission>? as}) =>
          create(as ?? worker, 20).reader.byCode(ProductCode.parse(raw));

      test('a manufacturer barcode finds its product', () async {
        final found = (await scan('6291000000006')).dataOrNull!;
        expect(found.id, const ProductId(6));
        expect(found.prices.wholesale, isNull, reason: 'worker');
      });

      test('an admin gets wholesale, as with get', () async {
        final found = (await scan('6291000000037', as: admin)).dataOrNull!;
        expect(found.prices.wholesale, isNotNull);
      });

      test('an internal label finds a product without barcode', () async {
        final found = (await scan('dw-000009')).dataOrNull!;
        expect(found.id, const ProductId(9));
        expect(found.barcode, isNull);
        expect(found.internalCode, 'DW-000009');
      });

      test('every product without a barcode has a label', () async {
        final all = (await create(worker, 100).reader.list(
          const CatalogQueryModel(barcode: BarcodeFilter.none),
        )).dataOrNull!.products;
        expect(all, isNotEmpty);
        expect(all.every((p) => p.internalCode != null), isTrue);
      });

      test('an unknown code is notFound with product_not_found', () async {
        final error = (await scan('4006381333931')).errorOrNull!;
        expect(error.type, ApiErrorType.notFound);
        expect(error.code, ProductCodeErrors.notFound);
        expect(
          (await scan('DW-999999')).errorOrNull?.code,
          ProductCodeErrors.notFound,
        );
      });

      test('a misread never reaches the server', () async {
        final error = (await scan('6291000000007')).errorOrNull!;
        expect(error.type, ApiErrorType.validation);
        expect(error.code, ProductCodeErrors.misread);
      });

      test('offline with nothing cached is a network error', () async {
        final h = create(worker, 20)..setOffline(offline: true);
        expect(
          (await h.reader.byCode(ProductCode.parse('6291000000006')))
              .errorOrNull
              ?.type,
          ApiErrorType.network,
        );
      });
    });

    test('offline with nothing cached is a network error', () async {
      final h = create(worker, 20)..setOffline(offline: true);
      expect(
        (await h.reader.list(const CatalogQueryModel())).errorOrNull?.type,
        ApiErrorType.network,
      );
      expect(
        (await h.reader.get(const ProductId(1))).errorOrNull?.type,
        ApiErrorType.network,
      );
      expect(
        (await h.filters.filters()).errorOrNull?.type,
        ApiErrorType.network,
      );
    });
  });
}
