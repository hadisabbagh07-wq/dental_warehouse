import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/products/data/requests/create_product_request.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/catalog_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:dental_warehouse/features/products/repo/products_writer_impl.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dio_for.dart';
import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/photo_fakes.dart';
import 'fake_laravel_catalog.dart';

typedef WriterHarness = ({
  ProductsWriter writer,
  CatalogReader reader,
  void Function({required bool admin}) setAdmin,
  void Function({required bool offline}) setOffline,
});

MoneyValue _usd(String v) => MoneyValue.parse(v, Currency.usd);
MoneyValue _syp(String v) => MoneyValue.parse(v, Currency.syp);

CreateProductRequest _request({
  String? productCode = 'NEW-001',
  String? barcode,
  int categoryId = 1,
  MoneyCurrency currency = MoneyCurrency.usd,
  List<PickedPhoto> images = const [],
  List<String> recognitionTexts = const [],
}) => CreateProductRequest(
  name: 'كومبوزيت تجريبي A2',
  categoryId: categoryId,
  priceCurrency: currency,
  costPrice: currency == MoneyCurrency.usd ? _usd('7.5') : _syp('1000'),
  firstPrice: currency == MoneyCurrency.usd ? _usd('10') : _syp('1330'),
  secondPrice: currency == MoneyCurrency.usd ? _usd('8.6') : _syp('1140'),
  productCode: productCode,
  barcode: barcode,
  manufacturer: '3M',
  initialStock: 40,
  minStockAlert: 5,
  images: images,
  recognitionTexts: recognitionTexts,
);

void main() {
  runWriterContract('FakeCatalogRepo', () {
    var isAdmin = true;
    final repo = FakeCatalogRepo(
      latency: Duration.zero,
      canAddProducts: () => isAdmin,
    );
    return (
      writer: repo,
      reader: repo,
      setAdmin: ({required bool admin}) => isAdmin = admin,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  runWriterContract('ProductsWriterImpl', () {
    final server = FakeLaravelCatalog();
    final cache = ProductsCache(FakeCachingServices());
    final api = CatalogWebServices(dioFor(server));
    return (
      writer: ProductsWriterImpl(api, cache),
      reader: CatalogRepoImpl(api, cache),
      setAdmin: ({required admin}) => server.admin = admin,
      setOffline: ({required offline}) => server.offline = offline,
    );
  });

  test('ProductsWriterImpl sends the Laravel multipart fields once', () async {
    final server = FakeLaravelCatalog();
    final writer = ProductsWriterImpl(
      CatalogWebServices(dioFor(server)),
      ProductsCache(FakeCachingServices()),
    );
    await writer.create(_request(barcode: ' '));
    expect(server.createdFields, {
      'name': 'كومبوزيت تجريبي A2',
      'category_id': '1',
      'price_currency': 'usd',
      'cost_price': '7.5',
      'first_price': '10',
      'second_price': '8.6',
      'product_code': 'NEW-001',
      'manufacturer': '3M',
      'initial_stock': '40',
      'min_stock_alert': '5',
    });
    expect(server.requests.where((r) => r.method == 'POST'), hasLength(1));
    expect(
      server.requests.single.headers['content-type'],
      contains('multipart/form-data'),
    );
  });

  test('ProductsWriterImpl sends the recognition texts one by one', () async {
    final server = FakeLaravelCatalog();
    final writer = ProductsWriterImpl(
      CatalogWebServices(dioFor(server)),
      ProductsCache(FakeCachingServices()),
    );
    final saved = await writer.create(
      _request(recognitionTexts: ['Filtek Z350', '7018A2']),
    );
    expect(
      server.createdFields,
      containsPair('recognition_texts[0]', 'Filtek Z350'),
    );
    expect(
      server.createdFields,
      containsPair('recognition_texts[1]', '7018A2'),
    );
    expect(saved.dataOrNull!.recognitionTexts, ['Filtek Z350', '7018A2']);
  });

  test('ProductsWriterImpl sends every photo in order as "images[]"; no '
      'photo, no file', () async {
    final server = FakeLaravelCatalog();
    final writer = ProductsWriterImpl(
      CatalogWebServices(dioFor(server)),
      ProductsCache(FakeCachingServices()),
    );
    await writer.create(_request(images: [samplePhoto, ...numberedPhotos]));
    final files = server.createdFiles;
    expect(files.map((f) => f.key).toSet(), {'images[]'});
    expect(files.map((f) => f.value.filename), [
      samplePhoto.fileName,
      for (final p in numberedPhotos) p.fileName,
    ]);
    expect(files.first.value.length, samplePhoto.bytes.length);
    expect(server.createdFields, contains('name'));
    expect(
      server.requests.single.sendTimeout,
      RequestConfiguration.uploadTimeout,
      reason: 'a slow upload must not look like a failed save',
    );
    await writer.create(_request(productCode: 'NEW-002'));
    expect(server.createdFiles, isEmpty);
  });

  test('FakeCatalogRepo keeps every photo, in order', () async {
    final repo = FakeCatalogRepo(latency: Duration.zero);
    final saved = await repo.create(
      _request(images: numberedPhotos.take(3).toList()),
    );
    final product = saved.dataOrNull!;
    expect(product.images, hasLength(3));
    expect(product.imageUrl, product.photoUrls.first);
    expect(product.photoUrls.toSet(), hasLength(3));
  });

  test('ProductsWriterImpl never retries a failed save', () async {
    final server = FakeLaravelCatalog()..failWith = 500;
    final writer = ProductsWriterImpl(
      CatalogWebServices(dioFor(server)),
      ProductsCache(FakeCachingServices()),
    );
    final result = await writer.create(_request());
    expect(result, isA<Failure<Object>>());
    expect(server.requests, hasLength(1));
  });
}

void runWriterContract(String name, WriterHarness Function() create) {
  group('$name contract', () {
    late WriterHarness h;
    setUp(() => h = create());

    test('an admin adds a product: the server answers it in both '
        'currencies, readable by id at once', () async {
      final p = (await h.writer.create(_request())).dataOrNull!;
      expect(p.name, 'كومبوزيت تجريبي A2');
      expect(p.productCode, 'NEW-001');
      expect(p.category.id, 1);
      expect(p.category.mainKey, 'dental');
      expect(p.prices.first.usd, _usd('10'));
      expect(p.prices.first.syp, _syp('1330'));
      expect(p.prices.second.usd, _usd('8.6'));
      expect(p.prices.second.syp, _syp('1140'));
      expect(p.stockQuantity, 40);
      expect(p.minStockAlert, 5);
      expect(p.isActive, isTrue);
      expect((await h.reader.product(p.id)).dataOrNull?.id, p.id);
    });

    test('prices sent in SYP come back in dollars too', () async {
      final p = (await h.writer.create(_request(currency: MoneyCurrency.syp)))
          .dataOrNull!;
      expect(p.prices.first.syp, _syp('1330'));
      expect(p.prices.first.usd, _usd('10'));
    });

    test('an empty product code: the server makes one', () async {
      final p = (await h.writer.create(_request(productCode: null)))
          .dataOrNull!;
      expect(p.productCode, startsWith('P-'));
    });

    test('a used product code is validation_failed on product_code', () async {
      final error = switch (await h.writer.create(
        _request(productCode: fakeCatalog.first.productCode),
      )) {
        Failure(:final error) => error,
        Success() => fail('expected a failure'),
      };
      expect(error.statusCode, 422);
      expect(error.code, ApiCodes.validationFailed);
      expect(error.fieldErrors.keys, contains('product_code'));
    });

    test('barcodeOwner: the product using it, or null; not in a cache '
        'when offline', () async {
      final used = fakeCatalog.first;
      Future<ApiResult<ProductModel?>> owner(String b) =>
          h.writer.barcodeOwner(b);
      expect((await owner(' ${used.barcode} ')).dataOrNull?.id, used.id);
      final free = await owner('4006381333931');
      expect(free, isA<Success<ProductModel?>>());
      expect(free.dataOrNull, isNull);
      h.setOffline(offline: true);
      expect(await owner(used.barcode!), isA<Failure<ProductModel?>>());
    });

    test('a worker gets 403 forbidden', () async {
      h.setAdmin(admin: false);
      final error = switch (await h.writer.create(_request())) {
        Failure(:final error) => error,
        Success() => fail('expected a failure'),
      };
      expect(error.statusCode, 403);
      expect(error.code, ApiCodes.forbidden);
    });

    test('offline is a network error', () async {
      h.setOffline(offline: true);
      final error = switch (await h.writer.create(_request())) {
        Failure(:final error) => error,
        Success() => fail('expected a failure'),
      };
      expect(error.type, ApiErrorType.network);
    });
  });
}
