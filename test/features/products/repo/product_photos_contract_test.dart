import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/catalog_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/product_photos_repo.dart';
import 'package:dental_warehouse/features/products/repo/product_photos_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dio_for.dart';
import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/photo_fakes.dart';
import 'fake_laravel_catalog.dart';

typedef _Harness = ({
  ProductPhotosRepo photos,
  CatalogReader reader,
  void Function({required bool admin}) setAdmin,
  void Function({required bool offline}) setOffline,
});

void main() {
  _contract('FakeCatalogRepo', () {
    var isAdmin = true;
    final repo = FakeCatalogRepo(
      latency: Duration.zero,
      canAddProducts: () => isAdmin,
    );
    return (
      photos: repo,
      reader: repo,
      setAdmin: ({required admin}) => isAdmin = admin,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  _contract('ProductPhotosRepoImpl', () {
    final server = FakeLaravelCatalog();
    final cache = ProductsCache(FakeCachingServices());
    final api = CatalogWebServices(dioFor(server));
    return (
      photos: ProductPhotosRepoImpl(api, cache),
      reader: CatalogRepoImpl(api, cache),
      setAdmin: ({required admin}) => server.admin = admin,
      setOffline: ({required offline}) => server.offline = offline,
    );
  });

  test('ProductPhotosRepoImpl never sends a failed upload twice', () async {
    final server = FakeLaravelCatalog()..failWith = 500;
    final repo = ProductPhotosRepoImpl(
      CatalogWebServices(dioFor(server)),
      ProductsCache(FakeCachingServices()),
    );
    expect(await repo.add(1, [samplePhoto]), isA<Failure<ProductModel>>());
    expect(server.requests, hasLength(1));
  });
}

void _contract(String name, _Harness Function() create) {
  group('$name photos contract', () {
    late _Harness h;
    setUp(() => h = create());

    List<int> ids(ApiResult<ProductModel> r) => [
      for (final i in r.dataOrNull!.orderedImages) i.id,
    ];

    test(
      'add, put in order, delete: the first is always the main one',
      () async {
        final [a, b, c] = ids(
          await h.photos.add(1, numberedPhotos.take(3).toList()),
        );
        final moved = await h.photos.arrange(1, [c, a, b]);
        expect(ids(moved), [c, a, b]);
        expect(moved.dataOrNull!.orderedImages.first.isPrimary, isTrue);
        final less = await h.photos.delete(1, c);
        expect(ids(less), [a, b]);
        expect(less.dataOrNull!.orderedImages.first.isPrimary, isTrue);
        expect(ids(await h.photos.add(1, [samplePhoto])).take(2), [a, b]);
        expect(ids(await h.reader.product(1)), hasLength(3));
      },
    );

    test('more than 6, or an order that misses a photo, is refused', () async {
      await h.photos.add(1, numberedPhotos);
      for (final result in [
        await h.photos.add(1, [samplePhoto]),
        await h.photos.arrange(1, [1]),
      ]) {
        final error = (result as Failure<ProductModel>).error;
        expect(error.statusCode, 422);
        expect(error.message, isNotEmpty);
      }
      expect(ids(await h.reader.product(1)), hasLength(6));
    });

    test('403 for a worker; offline is a network error', () async {
      h.setAdmin(admin: false);
      final refused = await h.photos.add(1, [samplePhoto]);
      expect((refused as Failure<ProductModel>).error.code, ApiCodes.forbidden);
      h.setOffline(offline: true);
      final offline = await h.photos.delete(1, 1);
      expect(
        (offline as Failure<ProductModel>).error.type,
        ApiErrorType.network,
      );
    });
  });
}
