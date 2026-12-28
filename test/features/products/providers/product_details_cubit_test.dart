import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_state.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_connection.dart';
import '../../../helpers/photo_fakes.dart';

ProductDetailsCubit _cubit(int id, {bool offline = false}) =>
    ProductDetailsCubit(
      FakeCatalogRepo(latency: Duration.zero)..offline = offline,
      FakeConnection(),
      id,
    );

void main() {
  blocTest<ProductDetailsCubit, ProductDetailsState>(
    'loads the product with its category',
    build: () => _cubit(63),
    act: (c) => c.load(),
    expect: () => [
      const ProductDetailsState.loading(),
      ProductDetailsState.success(
        product: fakeCatalog.firstWhere((p) => p.id == 63),
      ),
    ],
    verify: (c) {
      final p = (c.state as ProductDetailsSuccess).product;
      expect(p.category.parent?.id, fakePharmacyCategoryId);
    },
  );

  blocTest<ProductDetailsCubit, ProductDetailsState>(
    'a missing or inactive product is not found',
    build: () => _cubit(68),
    act: (c) async {
      await c.load();
    },
    expect: () => const [
      ProductDetailsState.loading(),
      ProductDetailsState.notFound(),
    ],
  );

  blocTest<ProductDetailsCubit, ProductDetailsState>(
    'offline is a failure that can be retried',
    build: () => _cubit(1, offline: true),
    act: (c) => c.load(),
    expect: () => const [
      ProductDetailsState.loading(),
      ProductDetailsState.failure(ApiError(ApiErrorType.network)),
    ],
  );

  test('refresh keeps the product on screen, also when offline', () async {
    final repo = FakeCatalogRepo(latency: Duration.zero);
    final c = ProductDetailsCubit(repo, FakeConnection(), 1);
    addTearDown(c.close);
    await c.load();
    final states = <ProductDetailsState>[];
    final sub = c.stream.listen(states.add);
    addTearDown(sub.cancel);
    repo.offline = true;
    await c.refresh();
    repo.offline = false;
    await repo.add(1, [samplePhoto]);
    await c.refresh();
    await pumpEventQueue();
    final shown = states.single as ProductDetailsSuccess;
    expect(shown.product.images, hasLength(1));
  });

  test('it follows the connection: offline is marked, back online the '
      'product is read again', () async {
    final repo = FakeCatalogRepo(latency: Duration.zero);
    final connection = FakeConnection();
    final c = ProductDetailsCubit(repo, connection, 1);
    addTearDown(c.close);
    ProductDetailsSuccess shown() => c.state as ProductDetailsSuccess;
    await c.load();
    expect(shown().connected, isTrue);

    connection.set(connected: false);
    await pumpEventQueue();
    expect(shown().connected, isFalse);

    await repo.adjustStock(1, difference: 5, note: 'جرد');
    connection.set(connected: true);
    await pumpEventQueue();
    expect(shown().connected, isTrue);
    expect(shown().product.stockQuantity, 45);
  });

  test('a product from the device while offline says so', () async {
    final connection = FakeConnection()..set(connected: false);
    final c = ProductDetailsCubit(
      FakeCatalogRepo(latency: Duration.zero),
      connection,
      1,
    );
    addTearDown(c.close);
    await c.load();
    expect((c.state as ProductDetailsSuccess).connected, isFalse);
  });

  test('a saved change shows at once', () async {
    final repo = FakeCatalogRepo(latency: Duration.zero);
    final c = ProductDetailsCubit(repo, FakeConnection(), 1);
    addTearDown(c.close);
    await c.load();
    final saved = (await repo.setBarcode(1, null)).dataOrNull!;
    c.show(saved);
    expect((c.state as ProductDetailsSuccess).product.barcode, isNull);
  });
}
