import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/providers/product_photos/product_photos_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/photo_fakes.dart';

void main() {
  late FakeCatalogRepo server;
  late FakePhotoPicker photos;

  setUp(() {
    server = FakeCatalogRepo(latency: Duration.zero);
    photos = FakePhotoPicker();
  });

  ProductPhotosCubit cubit([int id = 1]) =>
      ProductPhotosCubit(server, server, photos, id);
  ProductPhotosReady ready(ProductPhotosCubit c) =>
      c.state as ProductPhotosReady;
  List<int> ids(ProductPhotosCubit c) => [
    for (final i in ready(c).product.orderedImages) i.id,
  ];

  /// A loaded cubit whose product has [count] photos.
  Future<ProductPhotosCubit> loaded(int count) async {
    if (count > 0) await server.add(1, numberedPhotos.take(count).toList());
    final c = cubit();
    addTearDown(c.close);
    await c.load();
    return c;
  }

  TypeMatcher<ProductPhotosReady> showing(int count, {bool busy = false}) =>
      isA<ProductPhotosReady>()
          .having((s) => s.busy, 'busy', busy)
          .having((s) => s.product.images.length, 'photos', count);

  blocTest<ProductPhotosCubit, ProductPhotosState>(
    'loads, then an added photo is busy until the server answers',
    build: cubit,
    act: (c) async {
      await c.load();
      await c.add(PhotoSource.camera);
    },
    expect: () => [
      const ProductPhotosState.loading(),
      showing(0),
      showing(0, busy: true),
      showing(1),
    ],
    verify: (_) => expect(photos.limit, 6),
  );

  blocTest<ProductPhotosCubit, ProductPhotosState>(
    'offline, then retry; a missing product',
    build: () {
      server.offline = true;
      return cubit(999999);
    },
    act: (c) async {
      await c.load();
      server.offline = false;
      await c.load();
    },
    expect: () => [
      const ProductPhotosState.loading(),
      isA<ProductPhotosFailure>(),
      const ProductPhotosState.loading(),
      const ProductPhotosState.notFound(),
    ],
  );

  test('move sends the whole new order; remove takes one off', () async {
    final c = await loaded(3);
    final [a, b, d] = ids(c);
    await c.move(2, 0);
    expect(ids(c), [d, a, b]);
    await c.move(1, 1);
    await c.remove(0);
    expect(ids(c), [a, b]);
  });

  test('more than there is room for: what fits, with the reason; a full '
      'product opens no picker', () async {
    final c = await loaded(4);
    photos.next = PhotoPicked(numberedPhotos.take(3).toList());
    await c.add(PhotoSource.gallery);
    expect(photos.limit, 2);
    expect(ids(c), hasLength(6));
    expect(ready(c).pickError, PhotoError.tooMany);
    await c.add(PhotoSource.gallery);
    expect(photos.asked, hasLength(1));
  });

  test('a refused camera, a failure and closing the picker', () async {
    final c = await loaded(1);
    photos.next = const PhotoPickDenied();
    await c.add(PhotoSource.camera);
    expect(ready(c).pickError, PhotoError.accessDenied);
    photos.next = const PhotoPickFailed();
    await c.add(PhotoSource.camera);
    expect(ready(c).pickError, PhotoError.failed);
    photos.next = const PhotoPickCancelled();
    await c.add(PhotoSource.camera);
    expect(ids(c), hasLength(1));
  });

  test('a change that fails keeps the photos and says why', () async {
    final c = await loaded(2);
    final before = ids(c);
    server.offline = true;
    await c.remove(0);
    expect(ids(c), before);
    expect(ready(c).busy, isFalse);
    expect(ready(c).error?.type, ApiErrorType.network);
    server.offline = false;
    await c.remove(0);
    expect(ready(c).error, isNull);
    expect(ids(c), before.skip(1));
  });

  test('one change at a time', () async {
    final c = await loaded(3);
    final [_, b, d] = ids(c);
    final first = c.remove(0);
    unawaited(c.remove(1));
    await first;
    expect(ids(c), [b, d]);
  });

  test('the main photo comes first, wherever its sort order is', () {
    final p = withPhotos(fakeCatalog.first, numberedPhotos.take(2).toList());
    final json = p.toJson();
    expect(p.orderedImages.first.id, 1);
    final swapped = ProductModel.fromJson({
      ...json,
      'category': p.category.toJson(),
      'prices': p.prices.toJson(),
      'images': const [
        {'id': 1, 'url': 'a', 'sort_order': 0, 'is_primary': false},
        {'id': 2, 'url': 'b', 'sort_order': 1, 'is_primary': true},
      ],
    });
    expect(swapped.photoUrls, ['b', 'a']);
  });
}
