import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_state.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockReader extends Mock implements ProductsReader;

class _MockFilters extends Mock implements CatalogFiltersRepo;

const _offline = ApiError(ApiErrorType.network);
const _server = ApiError(ApiErrorType.server);

FakeProductsRepo _fake({Set<Permission> permissions = const {}}) =>
    FakeProductsRepo(
      permissions: () async => permissions,
      latency: Duration.zero,
    );

ProductDetailsCubit _cubit(FakeProductsRepo repo, int id) =>
    ProductDetailsCubit(repo, repo, ProductId(id));

void main() {
  final product1 = fakeProducts.first;
  final category1 = fakeCategories.firstWhere(
    (c) => c.id == product1.categoryId,
  );
  final brand1 = fakeBrands.firstWhere((b) => b.id == product1.brandId);

  blocTest<ProductDetailsCubit, ProductDetailsState>(
    'load: skeleton, then the product with its category and brand names',
    build: () => _cubit(_fake(), 1),
    act: (c) => c.load(),
    expect: () => [
      const ProductDetailsState.loading(),
      isA<ProductDetailsSuccess>()
          .having((s) => s.product.id, 'id', const ProductId(1))
          .having((s) => s.category, 'category', category1)
          .having((s) => s.brand, 'brand', brand1),
    ],
  );

  blocTest<ProductDetailsCubit, ProductDetailsState>(
    'Worker: the product carries no wholesale price',
    build: () => _cubit(_fake(), 1),
    act: (c) => c.load(),
    skip: 1,
    expect: () => [
      isA<ProductDetailsSuccess>().having(
        (s) => s.product.prices.wholesale,
        'wholesale',
        isNull,
      ),
    ],
  );

  blocTest<ProductDetailsCubit, ProductDetailsState>(
    'Admin (viewWholesalePrice): the product carries the cost price',
    build: () => _cubit(_fake(permissions: {Permission.viewWholesalePrice}), 1),
    act: (c) => c.load(),
    skip: 1,
    expect: () => [
      isA<ProductDetailsSuccess>().having(
        (s) => s.product.prices.wholesale,
        'wholesale',
        product1.prices.wholesale,
      ),
    ],
  );

  blocTest<ProductDetailsCubit, ProductDetailsState>(
    'an unknown id is not found',
    build: () => _cubit(_fake(), 9999),
    act: (c) => c.load(),
    expect: () => [
      const ProductDetailsState.loading(),
      const ProductDetailsState.notFound(),
    ],
  );

  blocTest<ProductDetailsCubit, ProductDetailsState>(
    'the cost starts hidden; toggle shows and hides it; hideCost hides it',
    build: () => _cubit(_fake(permissions: {Permission.viewWholesalePrice}), 1),
    act: (c) async {
      await c.load();
      c
        ..toggleCost()
        ..hideCost()
        ..toggleCost()
        ..toggleCost()
        ..hideCost();
    },
    skip: 1,
    expect: () => [
      isA<ProductDetailsSuccess>().having((s) => s.costVisible, 'shown', false),
      isA<ProductDetailsSuccess>().having((s) => s.costVisible, 'shown', true),
      isA<ProductDetailsSuccess>().having((s) => s.costVisible, 'shown', false),
      isA<ProductDetailsSuccess>().having((s) => s.costVisible, 'shown', true),
      isA<ProductDetailsSuccess>().having((s) => s.costVisible, 'shown', false),
    ],
  );

  blocTest<ProductDetailsCubit, ProductDetailsState>(
    'Worker: no cost, so the toggle does nothing',
    build: () => _cubit(_fake(), 1),
    act: (c) async {
      await c.load();
      c.toggleCost();
    },
    skip: 2,
    expect: () => <ProductDetailsState>[],
  );

  group('failures', () {
    late _MockReader reader;
    late _MockFilters filters;

    setUp(() {
      reader = _MockReader();
      filters = _MockFilters();
      when(filters.filters)
          .thenAnswer((_) async => const Success(fakeCatalogFilters));
    });

    blocTest<ProductDetailsCubit, ProductDetailsState>(
      'offline: failure with the network error',
      build: () {
        when(() => reader.get(const ProductId(1)))
            .thenAnswer((_) async => const Failure(_offline));
        return ProductDetailsCubit(reader, filters, const ProductId(1));
      },
      act: (c) => c.load(),
      expect: () => [
        const ProductDetailsState.loading(),
        const ProductDetailsState.failure(_offline),
      ],
    );

    blocTest<ProductDetailsCubit, ProductDetailsState>(
      'retry after an error: skeleton again, then the product',
      build: () {
        var calls = 0;
        when(() => reader.get(const ProductId(1))).thenAnswer(
          (_) async =>
              calls++ == 0 ? const Failure(_server) : Success(product1),
        );
        return ProductDetailsCubit(reader, filters, const ProductId(1));
      },
      act: (c) async {
        await c.load();
        await c.load();
      },
      expect: () => [
        const ProductDetailsState.loading(),
        const ProductDetailsState.failure(_server),
        const ProductDetailsState.loading(),
        ProductDetailsState.success(
          product: product1,
          category: category1,
          brand: brand1,
        ),
      ],
    );

    blocTest<ProductDetailsCubit, ProductDetailsState>(
      'names fail to load: the product still shows, without them',
      build: () {
        when(() => reader.get(const ProductId(1)))
            .thenAnswer((_) async => Success(product1));
        when(filters.filters).thenAnswer((_) async => const Failure(_offline));
        return ProductDetailsCubit(reader, filters, const ProductId(1));
      },
      act: (c) => c.load(),
      expect: () => [
        const ProductDetailsState.loading(),
        ProductDetailsState.success(product: product1),
      ],
    );

    blocTest<ProductDetailsCubit, ProductDetailsState>(
      'closed before the answer: emits nothing more',
      build: () {
        when(() => reader.get(const ProductId(1)))
            .thenAnswer((_) async => Success(product1));
        return ProductDetailsCubit(reader, filters, const ProductId(1));
      },
      act: (c) async {
        final pending = c.load();
        await c.close();
        await pending;
      },
      expect: () => [const ProductDetailsState.loading()],
    );
  });
}
