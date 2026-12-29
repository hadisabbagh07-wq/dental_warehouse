import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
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
  final checked = <String>[];

  @override
  Future<ApiResult<ProductModel?>> barcodeOwner(String barcode) {
    checked.add(barcode);
    return inner.barcodeOwner(barcode);
  }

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

  ProductFormCubit cubit() => ProductFormCubit(
    server,
    spy,
    photos,
    server,
    startCurrency: Currency.usd,
  );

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

  group('units', () {
    Future<ProductFormCubit> withUnits() async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      fill(c);
      expect(editing(c).unitOptions, isNull);
      await c.addUnits();
      return c;
    }

    void box(ProductFormCubit c, {String barcode = 'BOX-9'}) {
      c.setUnits(editing(c).values.units.withBase(1).added());
      final row = editing(c).values.units.extra.single;
      c.setUnits(
        editing(c).values.units.replaced(
          row.copyWith(
            unitId: 2,
            factor: '10',
            firstPrice: '90',
            barcode: barcode,
          ),
        ),
      );
    }

    test('sent with the product', () async {
      final c = await withUnits();
      expect(editing(c).unitOptions, isNotEmpty);
      box(c);
      await c.submit();
      final product = (c.state as ProductFormSaved).product;
      expect(product.units.map((u) => (u.name, u.factor)), [
        ('قطعة', 1),
        ('علبة', 10),
      ]);
    });

    test('wrong units and wrong fields show together', () async {
      final c = await withUnits();
      c
        ..edit(ProductDraft.nameField, (v) => v.copyWith(name: ''))
        ..setUnits(editing(c).values.units.added());
      await c.submit();
      expect(editing(c).fieldErrors.keys, {
        'name',
        'units.0.unit_id',
        'units.1.unit_id',
        'units.1.factor',
      });
      c.setUnits(const UnitsDraft(base: 1), field: 'units.0.unit_id');
      expect(editing(c).fieldErrors.keys, isNot(contains('units.0.unit_id')));
      c.removeUnits();
      expect(editing(c).fieldErrors.keys, {'name'});
      expect(editing(c).unitOptions, isNull);
    });

    test('the barcode of another product is named on the unit', () async {
      final c = await withUnits();
      box(c, barcode: fakeCatalog.first.barcode!);
      await c.submit();
      expect(editing(c).fieldErrors, {
        'units.1.barcode': [
          ProductDraftError.barcodeTaken,
          fakeCatalog.first.name,
        ],
      });
      expect(editing(c).submitting, isFalse);
    });

    test('offline: the reason, then retry', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      server.offline = true;
      await c.addUnits();
      expect(editing(c).unitsError?.type, ApiErrorType.network);
      expect(editing(c).loadingUnits, isFalse);
      server.offline = false;
      await c.addUnits();
      expect(editing(c).unitOptions, isNotEmpty);
      expect(editing(c).unitsError, isNull);
    });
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
      worker,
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
      await c.addPhotos(PhotoSource.camera);
      expect(photos.asked, [PhotoSource.camera]);
      expect(editing(c).values.photos, [samplePhoto]);
      await c.submit();
      expect(spy.sent.single.images, [samplePhoto]);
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
      expect(spy.sent.single.images, isEmpty);
    });

    test('cancelling keeps the photos; remove takes one off', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      await c.addPhotos(PhotoSource.gallery);
      photos.next = const PhotoPickCancelled();
      await c.addPhotos(PhotoSource.gallery);
      expect(editing(c).values.photos, [samplePhoto]);
      c.removePhoto(0);
      expect(editing(c).values.photos, isEmpty);
    });

    test('several photos: the limit is the room left, in order', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      photos.next = PhotoPicked(numberedPhotos.take(4).toList());
      await c.addPhotos(PhotoSource.gallery);
      expect(photos.limit, 6);
      photos.next = PhotoPicked([numberedPhotos[4]]);
      await c.addPhotos(PhotoSource.camera);
      expect(photos.limit, 2);
      expect(editing(c).values.photos, numberedPhotos.take(5));
    });

    test('more photos than fit: the first ones stay, with the reason; a '
        'full product asks for no more', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      photos.next = PhotoPicked([...numberedPhotos, samplePhoto]);
      await c.addPhotos(PhotoSource.gallery);
      expect(editing(c).values.photos, numberedPhotos);
      expect(editing(c).fieldErrors[ProductFormCubit.photoField], [
        PhotoError.tooMany,
      ]);
      await c.addPhotos(PhotoSource.gallery);
      expect(photos.asked, hasLength(1));
      c.removePhoto(5);
      expect(editing(c).fieldErrors, isEmpty);
    });

    test('moving changes the main photo and what is uploaded', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      fill(c);
      final [a, b, d, ...] = numberedPhotos;
      photos.next = PhotoPicked([a, b, d]);
      await c.addPhotos(PhotoSource.gallery);
      c.movePhoto(2, 0);
      expect(editing(c).values.photos, [d, a, b]);
      c.movePhoto(0, 1);
      expect(editing(c).values.photos, [a, d, b]);
      await c.submit();
      expect(spy.sent.single.images, [a, d, b]);
    });

    test('a refused camera or a failure is an error under the photo; a new '
        'photo clears it', () async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      photos.next = const PhotoPickDenied();
      await c.addPhotos(PhotoSource.camera);
      expect(editing(c).fieldErrors[ProductFormCubit.photoField], [
        PhotoError.accessDenied,
      ]);
      photos.next = const PhotoPickFailed();
      await c.addPhotos(PhotoSource.camera);
      expect(editing(c).fieldErrors[ProductFormCubit.photoField], [
        PhotoError.failed,
      ]);
      photos.next = PhotoPicked([samplePhoto]);
      await c.addPhotos(PhotoSource.camera);
      expect(editing(c).fieldErrors, isNot(contains('image')));
    });
  });

  group('barcode', () {
    Future<ProductFormCubit> withBarcode(String barcode) async {
      final c = cubit();
      addTearDown(c.close);
      await c.load();
      fill(c);
      c.edit(ProductDraft.barcodeField, (v) => v.copyWith(barcode: barcode));
      return c;
    }

    test('of another product: its name, and nothing is saved', () async {
      final used = fakeCatalog.first;
      final c = await withBarcode(used.barcode!);
      await c.submit();
      expect(spy.sent, isEmpty);
      final s = editing(c);
      expect(s.submitting, isFalse);
      expect(s.fieldErrors[ProductDraft.barcodeField], [
        ProductDraftError.barcodeTaken,
      ]);
      expect(s.barcodeOwner, used.name);
      c.edit(
        ProductDraft.barcodeField,
        (v) => v.copyWith(barcode: '4006381333931'),
      );
      expect(editing(c).fieldErrors, isEmpty);
      await c.submit();
      expect(spy.sent.single.barcode, '4006381333931');
      expect(c.state, isA<ProductFormSaved>());
    });

    test('that cannot be checked is not saved', () async {
      final c = await withBarcode('4006381333931');
      server.offline = true;
      await c.submit();
      expect(spy.sent, isEmpty);
      expect(editing(c).error?.type, ApiErrorType.network);
      expect(editing(c).submitting, isFalse);
    });

    test('left empty: nothing to check', () async {
      final c = await withBarcode('  ');
      await c.submit();
      expect(spy.checked, isEmpty);
      expect(spy.sent, hasLength(1));
    });
  });

  test('box texts are cleaned and sent; a refused one can be fixed', () async {
    final c = cubit();
    await c.load();
    fill(c);
    c.setRecognitionTexts([for (var i = 0; i < 6; i++) 'TEXT $i']);
    expect(c.state.isDirty, isTrue);
    await c.submit();
    expect(editing(c).fieldErrors, contains('recognition_texts'));
    c.setRecognitionTexts([' Filtek  Z350 ', '', '7018A2']);
    expect(editing(c).fieldErrors, isEmpty);
    await c.submit();
    expect(spy.sent.last.recognitionTexts, ['Filtek Z350', '7018A2']);
    expect(c.state, isA<ProductFormSaved>());
  });
}
