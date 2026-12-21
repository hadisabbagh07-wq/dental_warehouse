import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/products/data/requests/create_product_request.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/photo_fakes.dart';

/// Records what is sent, then answers like the fake server.
final class _Spy implements ProductsWriter {
  new(this.inner);

  final FakeCatalogRepo inner;
  final sent = <CreateProductRequest>[];

  @override
  Future<ApiResult<ProductModel>> create(CreateProductRequest request) {
    sent.add(request);
    return inner.create(request);
  }
}

void main() {
  late FakeCatalogRepo server;
  late _Spy spy;
  late FakePhotoPicker photos;

  setUp(() {
    server = FakeCatalogRepo(latency: Duration.zero);
    spy = _Spy(server);
    photos = FakePhotoPicker();
  });

  ProductFormCubit cubit() =>
      ProductFormCubit(server, spy, photos, startCurrency: Currency.usd);

  ProductFormEditing editing(ProductFormCubit c) =>
      c.state as ProductFormEditing;

  void fill(ProductFormCubit c, {String code = 'NEW-001'}) => c
    ..edit(ProductDraft.nameField, (v) => v.copyWith(name: ' كومبوزيت A2 '))
    ..edit(ProductDraft.categoryField, (v) => v.copyWith(categoryId: 1))
    ..edit(ProductDraft.costField, (v) => v.copyWith(costPrice: '7.5'))
    ..edit(ProductDraft.firstField, (v) => v.copyWith(firstPrice: '10'))
    ..edit(ProductDraft.secondField, (v) => v.copyWith(secondPrice: '8.60'))
    ..edit(ProductDraft.productCodeField, (v) => v.copyWith(productCode: code));

  blocTest<ProductFormCubit, ProductFormState>(
    'loads the category tree into an empty form in the start currency',
    build: cubit,
    act: (c) => c.load(),
    expect: () => [
      const ProductFormState.loading(),
      isA<ProductFormEditing>()
          .having((s) => s.categories, 'categories', fakeCategoryTree)
          .having((s) => s.values.currency, 'currency', Currency.usd)
          .having((s) => s.isDirty, 'dirty', isFalse),
    ],
  );

  blocTest<ProductFormCubit, ProductFormState>(
    'categories offline: failure, then retry',
    build: () {
      server.offline = true;
      return cubit();
    },
    act: (c) async {
      await c.load();
      server.offline = false;
      await c.load();
    },
    expect: () => [
      const ProductFormState.loading(),
      isA<ProductFormFailure>().having(
        (s) => s.error.type,
        'type',
        ApiErrorType.network,
      ),
      const ProductFormState.loading(),
      isA<ProductFormEditing>(),
    ],
  );

  test('the price names follow the main category; none before one is '
      'chosen', () async {
    final c = cubit();
    addTearDown(c.close);
    await c.load();
    expect(editing(c).priceLabels, isNull);
    c.edit(ProductDraft.categoryField, (v) => v.copyWith(categoryId: 1));
    expect(editing(c).chosen?.main.id, fakeDentalCategoryId);
    expect(editing(c).chosen?.sub?.id, 1);
    expect(editing(c).priceLabels, PriceLabelSet.doctorStudent);
    c.edit(
      ProductDraft.categoryField,
      (v) => v.copyWith(categoryId: fakePharmacyCategoryId),
    );
    expect(editing(c).chosen?.sub, isNull);
    expect(editing(c).priceLabels, PriceLabelSet.pharmacistPublic);
  });

  test('invalid input never reaches the server; editing a field clears '
      'its error', () async {
    final c = cubit();
    addTearDown(c.close);
    await c.load();
    await c.submit();
    expect(spy.sent, isEmpty);
    expect(editing(c).fieldErrors.keys, {
      ProductDraft.nameField,
      ProductDraft.categoryField,
      ProductDraft.costField,
      ProductDraft.firstField,
      ProductDraft.secondField,
    });
    c.edit(ProductDraft.nameField, (v) => v.copyWith(name: 'x'));
    expect(editing(c).fieldErrors.keys, isNot(contains('name')));
  });

  blocTest<ProductFormCubit, ProductFormState>(
    'sends the cleaned product once, then saved with the server answer',
    build: cubit,
    act: (c) async {
      await c.load();
      fill(c);
      await c.submit();
    },
    skip: 8,
    expect: () => [
      isA<ProductFormEditing>().having((s) => s.submitting, 'saving', isTrue),
      isA<ProductFormSaved>().having(
        (s) => s.product.productCode,
        'code',
        'NEW-001',
      ),
    ],
    verify: (_) {
      final sent = spy.sent.single;
      expect(sent.name, 'كومبوزيت A2');
      expect(sent.priceCurrency, MoneyCurrency.usd);
      expect(sent.costPrice, MoneyValue.parse('7.5', Currency.usd));
      expect(sent.toFields()['second_price'], '8.6');
    },
  );

  test("the server's field errors land on their fields", () async {
    final c = cubit();
    addTearDown(c.close);
    await c.load();
    fill(c, code: fakeCatalog.first.productCode);
    await c.submit();
    final s = editing(c);
    expect(s.submitting, isFalse);
    expect(s.error, isNull);
    expect(s.fieldErrors[ProductDraft.productCodeField], [
      'رمز المنتج مستخدم من قبل.',
    ]);
  });

  test('a 403 stays on the form as an error, never retried', () async {
    final worker = FakeCatalogRepo(
      latency: Duration.zero,
      canAddProducts: () => false,
    );
    final c = ProductFormCubit(
      worker,
      _Spy(worker),
      photos,
      startCurrency: Currency.usd,
    );
    addTearDown(c.close);
    await c.load();
    fill(c);
    await c.submit();
    expect(editing(c).error?.code, ApiCodes.forbidden);
    expect(editing(c).fieldErrors, isEmpty);
  });

  group('photo', () {
    test('a photo from the camera is uploaded with the product', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      fill(c);
      await c.pickPhoto(PhotoSource.camera);
      expect(photos.asked, [PhotoSource.camera]);
      expect(editing(c).values.photo, same(samplePhoto));
      await c.submit();
      expect(spy.sent.single.image, same(samplePhoto));
    });

    test('empty starting quantity and stock alert start empty and are not '
        'sent (server defaults)', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      expect(editing(c).values.initialStock, isEmpty);
      expect(editing(c).values.minStockAlert, isEmpty);
      fill(c);
      await c.submit();
      final fields = spy.sent.single.toFields();
      expect(fields, isNot(contains('initial_stock')));
      expect(fields, isNot(contains('min_stock_alert')));
    });

    test('no photo: nothing is uploaded', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      fill(c);
      await c.submit();
      expect(spy.sent.single.image, isNull);
    });

    test('cancelling keeps the current photo; remove clears it', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      await c.pickPhoto(PhotoSource.gallery);
      photos.next = const PhotoPickCancelled();
      await c.pickPhoto(PhotoSource.gallery);
      expect(editing(c).values.photo, same(samplePhoto));
      c.removePhoto();
      expect(editing(c).values.photo, isNull);
    });

    test('a refused camera or a failure is an error under the photo; a new '
        'photo clears it', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      photos.next = const PhotoPickDenied();
      await c.pickPhoto(PhotoSource.camera);
      expect(editing(c).fieldErrors[ProductFormCubit.photoField], [
        PhotoError.accessDenied,
      ]);
      photos.next = const PhotoPickFailed();
      await c.pickPhoto(PhotoSource.camera);
      expect(editing(c).fieldErrors[ProductFormCubit.photoField], [
        PhotoError.failed,
      ]);
      photos.next = PhotoPicked(samplePhoto);
      await c.pickPhoto(PhotoSource.camera);
      expect(editing(c).fieldErrors, isNot(contains('image')));
    });
  });
}
