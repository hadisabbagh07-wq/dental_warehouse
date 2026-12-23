import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/catalog_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dio_for.dart';
import '../../../helpers/fake_caching_services.dart';
import 'fake_laravel_catalog.dart';

typedef CatalogHarness = ({
  CatalogReader reader,
  void Function({required bool offline}) setOffline,
});

void main() {
  runCatalogContract('FakeCatalogRepo', () {
    // A device that has cached nothing yet, like CatalogRepoImpl here.
    final repo = FakeCatalogRepo(latency: Duration.zero, cachedIds: {});
    return (
      reader: repo,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  runCatalogContract('CatalogRepoImpl', () {
    final server = FakeLaravelCatalog();
    return (
      reader: CatalogRepoImpl(
        CatalogWebServices(dioFor(server)),
        ProductsCache(FakeCachingServices()),
      ),
      setOffline: ({required offline}) => server.offline = offline,
    );
  });
}

void runCatalogContract(String name, CatalogHarness Function() create) {
  group('$name contract', () {
    late CatalogHarness h;
    setUp(() => h = create());

    Future<List<int>> ids(ProductsQueryRequest q) async => [
      for (final p in (await h.reader.products(q)).dataOrNull!.items) p.id,
    ];

    test('lists active products only, 15 per page by default', () async {
      final page = (await h.reader.products(const ProductsQueryRequest()))
          .dataOrNull!;
      expect(page.items, hasLength(15));
      expect(page.items.every((p) => p.isActive), isTrue);
      final all = await ids(const ProductsQueryRequest(perPage: 100));
      expect(all, isNot(contains(68)));
      expect(all, isNot(contains(69)));
      expect(all, hasLength(67));
    });

    test('a main category includes its subcategories', () async {
      expect(
        await ids(
          const ProductsQueryRequest(
            categoryId: fakePharmacyCategoryId,
            perPage: 100,
          ),
        ),
        [61, 62, 63, 64, 65, 66, 67],
      );
      expect(
        await ids(const ProductsQueryRequest(categoryId: 202, perPage: 100)),
        [63, 64],
      );
    });

    test('search matches name, code, manufacturer and barcode', () async {
      expect(await ids(const ProductsQueryRequest(search: 'باراسيتامول')), [
        61,
      ]);
      expect(await ids(const ProductsQueryRequest(search: 'med-004')), [63]);
      expect(await ids(const ProductsQueryRequest(search: 'sensodyne')), [67]);
      expect(await ids(const ProductsQueryRequest(search: '6291000000617')), [
        61,
      ]);
    });

    test('manufacturer and low stock filters', () async {
      expect(
        await ids(
          const ProductsQueryRequest(manufacturer: 'unipharma', perPage: 100),
        ),
        [65],
      );
      final low = (await h.reader.products(
        const ProductsQueryRequest(lowStock: true, perPage: 100),
      )).dataOrNull!.items;
      expect(low, isNotEmpty);
      expect(low.every((p) => p.isLowStock || p.stockQuantity <= 0), isTrue);
    });

    test('a product by id; inactive or missing is product_not_found', () async {
      final p = (await h.reader.product(63)).dataOrNull!;
      expect(p.productCode, 'MED-004');
      expect(p.category.mainKey, 'pharmacists');
      expect(p.priceLabels, PriceLabelSet.pharmacistPublic);
      expect(
        (await h.reader.product(68)).errorOrNull,
        isA<ApiError>()
            .having((e) => e.type, 'type', ApiErrorType.notFound)
            .having((e) => e.code, 'code', ApiCodes.productNotFound),
      );
      expect(
        (await h.reader.product(999)).errorOrNull?.code,
        ApiCodes.productNotFound,
      );
    });

    test('by barcode or product code', () async {
      expect((await h.reader.byCode('6291000000617')).dataOrNull?.id, 61);
      expect((await h.reader.byCode('MED-005')).dataOrNull?.id, 64);
      expect(
        (await h.reader.byCode('6291000000693')).errorOrNull?.code,
        ApiCodes.productNotFound,
        reason: 'inactive',
      );
      expect(
        (await h.reader.byCode('0000')).errorOrNull?.type,
        ApiErrorType.notFound,
      );
      expect(
        (await h.reader.byCode('  ')).errorOrNull,
        CatalogReader.misreadError,
      );
    });

    test('the category tree has two levels', () async {
      final tree = (await h.reader.categories()).dataOrNull!;
      expect(tree.map((c) => c.id), [
        fakeDentalCategoryId,
        fakePharmacyCategoryId,
      ]);
      expect(tree.first.type, CategoryType.category);
      expect(tree.first.subcategories, hasLength(8));
      expect(tree.last.subcategories.map((c) => c.id), [201, 202, 203]);
      expect(
        tree.last.subcategories.every(
          (c) => c.type == CategoryType.subcategory && c.parentId == 200,
        ),
        isTrue,
      );
    });

    test('type-ahead: a blank text answers no hits', () async {
      expect((await h.reader.search('  ')).dataOrNull!.hits, isEmpty);
    });

    test('type-ahead: one price, no category, until the product is '
        'cached; then the full product', () async {
      final cold = (await h.reader.search('CMP-101')).dataOrNull!;
      final hit = cold.hits.single as SearchOnlyHit;
      expect(hit.item.productCode, 'CMP-101');
      expect(hit.item.price.tier, PriceTier.first);
      final second = (await h.reader.search(
        'CMP-101',
        tier: PriceTier.second,
      )).dataOrNull!.hits;
      if (second.first case SearchOnlyHit(:final item)) {
        expect(item.price.tier, PriceTier.second);
      }
      expect(cold.cachedAt, isNull);

      final product = (await h.reader.product(hit.id)).dataOrNull!;
      final warm = (await h.reader.search('CMP-101')).dataOrNull!;
      expect(warm.hits.single, KnownProductHit(product));
      expect(hit.item.price.pair, product.prices.first);
    });

    test('type-ahead: inactive products never come out', () async {
      final all = (await h.reader.search('a', limit: 200)).dataOrNull!;
      final ids = {for (final hit in all.hits) hit.id};
      expect(ids, isNot(contains(68)));
      expect(ids, isNot(contains(69)));
    });

    test('offline without a cache fails with a network error', () async {
      h.setOffline(offline: true);
      expect(
        (await h.reader.products(const ProductsQueryRequest())).errorOrNull,
        const ApiError(ApiErrorType.network),
      );
    });
  });
}
