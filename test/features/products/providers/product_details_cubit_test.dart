import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_state.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';

ProductDetailsCubit _cubit(int id, {bool offline = false}) =>
    ProductDetailsCubit(
      FakeCatalogRepo(latency: Duration.zero)..offline = offline,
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
}
