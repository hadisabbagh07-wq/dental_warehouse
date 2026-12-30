import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/catalog_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:dental_warehouse/features/products/repo/product_editor_impl.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dio_for.dart';
import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/unit_products.dart';
import 'fake_laravel_catalog.dart';

typedef _Harness = ({
  ProductEditor editor,
  void Function({required bool admin}) setAdmin,
  void Function({required bool offline}) setOffline,
});

final List<ProductModel> _seed = [unitProduct, ...fakeCatalog.skip(1)];

void main() {
  _contract('FakeCatalogRepo', () {
    var isAdmin = true;
    final repo = FakeCatalogRepo(
      seed: _seed,
      latency: Duration.zero,
      canAddProducts: () => isAdmin,
    );
    return (
      editor: repo,
      setAdmin: ({required admin}) => isAdmin = admin,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  late FakeLaravelCatalog server;
  late ProductsCache cache;
  ProductEditorImpl impl() {
    server = FakeLaravelCatalog(products: _seed);
    cache = ProductsCache(FakeCachingServices());
    return ProductEditorImpl(CatalogWebServices(dioFor(server)), cache);
  }

  _contract('ProductEditorImpl', () {
    final editor = impl();
    return (
      editor: editor,
      setAdmin: ({required admin}) => server.admin = admin,
      setOffline: ({required offline}) => server.offline = offline,
    );
  });

  group('ProductEditorImpl', () {
    test('a product barcode is a PATCH of that field only', () async {
      final editor = impl();
      await editor.setBarcode(2, 'NEW-2');
      expect(server.requests.single.method, 'PATCH');
      expect(server.requests.single.data, {'barcode': 'NEW-2'});
      await editor.setBarcode(2, null);
      expect(server.requests.last.data, {'barcode': null});
      expect(
        cache.cachedProducts()!.products.singleWhere((p) => p.id == 2).barcode,
        isNull,
      );
    });

    test('a unit barcode sends the whole list as the server has it now, '
        'with no price or discount', () async {
      final editor = impl();
      await editor.setBarcode(1, 'CARTON-1', unitId: 8);
      expect(server.requests.map((r) => r.method), ['GET', 'PATCH']);
      expect(server.requests.last.data, {
        'units': [
          {'unit_id': 1, 'factor': 1, 'is_base': true},
          {'unit_id': 2, 'factor': 10, 'is_base': false},
          {'unit_id': 8, 'factor': 40, 'is_base': false, 'barcode': 'CARTON-1'},
        ],
      });
    });

    test('units: prices and barcodes as set, never a discount', () async {
      final editor = impl();
      await editor.setUnits(1, [
        const UnitDefinition.base(1),
        UnitDefinition(
          unitId: 2,
          factor: 12,
          firstPrice: MoneyValue.parse('99.5', Currency.usd),
        ),
      ]);
      expect(server.requests.single.data, {
        'units': [
          {'unit_id': 1, 'factor': 1, 'is_base': true},
          {
            'unit_id': 2,
            'factor': 12,
            'is_base': false,
            'first_price': 99.5,
            'second_price': null,
            'barcode': null,
          },
        ],
      });
    });

    test('recognition texts are a PATCH of that field only, and join the '
        'device cache', () async {
      final editor = impl();
      await editor.setRecognitionTexts(2, ['Filtek Z350', '7018A2']);
      expect(server.requests.single.method, 'PATCH');
      expect(server.requests.single.data, {
        'recognition_texts': ['Filtek Z350', '7018A2'],
      });
      final cached = cache.cachedProducts()!.products;
      expect(cached.singleWhere((p) => p.id == 2).recognitionTexts, [
        'Filtek Z350',
        '7018A2',
      ]);
    });

    test('the stock change is one signed adjustment with its note', () async {
      final editor = impl();
      await editor.adjustStock(2, difference: -3, note: 'تالف');
      expect(server.requests.single.uri.path, endsWith('/products/2/stock'));
      expect(server.requests.single.data, {
        'type': 'adjustment',
        'quantity': -3,
        'note': 'تالف',
      });
    });

    test('nothing is sent twice after a server error', () async {
      final editor = impl();
      server.failWith = 500;
      expect(
        await editor.adjustStock(2, difference: 5, note: 'جرد'),
        isA<Failure<int>>(),
      );
      expect(await editor.setBarcode(2, 'X'), isA<Failure<ProductModel>>());
      expect(server.requests, hasLength(2));
    });

    test('latest never answers from the device', () async {
      final editor = impl();
      await CatalogRepoImpl(
        CatalogWebServices(dioFor(server)),
        cache,
      ).product(2);
      server.offline = true;
      final result = await editor.latest(2);
      expect(
        (result as Failure<ProductModel>).error.type,
        ApiErrorType.network,
      );
    });
  });
}

void _contract(String name, _Harness Function() create) {
  group('$name editor contract', () {
    late _Harness h;
    setUp(() => h = create());

    test('sets, changes and removes the product barcode', () async {
      final set = await h.editor.setBarcode(9, 'NEW-9');
      expect(set.dataOrNull!.barcode, 'NEW-9');
      final removed = await h.editor.setBarcode(9, null);
      expect(removed.dataOrNull!.barcode, isNull);
      expect((await h.editor.latest(9)).dataOrNull!.barcode, isNull);
    });

    test('a unit barcode leaves the other units as they were', () async {
      final set = await h.editor.setBarcode(1, 'CARTON-1', unitId: 8);
      expect(
        [for (final u in set.dataOrNull!.units) (u.unitId, u.barcode)],
        [(1, unitProduct.barcode), (2, '6291000009016'), (8, 'CARTON-1')],
      );
      final removed = await h.editor.setBarcode(1, null, unitId: 2);
      expect(
        [for (final u in removed.dataOrNull!.units) u.barcode],
        [unitProduct.barcode, null, 'CARTON-1'],
      );
    });

    test('a unit the product no longer has is not found', () async {
      final result = await h.editor.setBarcode(1, 'X-1', unitId: 77);
      expect(
        (result as Failure<ProductModel>).error.type,
        ApiErrorType.notFound,
      );
    });

    test('replaces the whole list of units', () async {
      final set = await h.editor.setUnits(1, [
        const UnitDefinition.base(1),
        UnitDefinition(
          unitId: 3,
          factor: 20,
          firstPrice: MoneyValue.parse('150', Currency.usd),
          barcode: 'BAG-1',
        ),
      ]);
      final [base, bag] = set.dataOrNull!.units;
      expect((base.name, base.barcode), ('قطعة', unitProduct.barcode));
      expect((bag.name, bag.factor, bag.barcode), ('كيس', 20, 'BAG-1'));
      expect(bag.priceOf(PriceTier.first)!.usd.toDecimalString(), '150');
      expect(bag.priceOf(PriceTier.second), isNull);
      expect(set.dataOrNull!.stockBreakdown.map((p) => (p.name, p.qty)), [
        ('كيس', 2),
        ('قطعة', 3),
      ]);
      final none = await h.editor.setUnits(1, const []);
      expect(none.dataOrNull!.units, isEmpty);
    });

    test('the base unit is locked while there is stock', () async {
      final result = await h.editor.setUnits(1, [const UnitDefinition.base(5)]);
      final error = (result as Failure<ProductModel>).error;
      expect(error.code, ApiCodes.baseUnitLocked);
      expect(error.message, isNotEmpty);
    });

    test('a used barcode is refused with the server message', () async {
      final result = await h.editor.setBarcode(9, '6291000009016');
      final error = (result as Failure<ProductModel>).error;
      expect(error.code, ApiCodes.validationFailed);
      expect(error.fieldErrors['barcode'], isNotEmpty);
    });

    test('adjusts the stock both ways and answers the new quantity', () async {
      final before = (await h.editor.latest(2)).dataOrNull!.stockQuantity;
      final more = await h.editor.adjustStock(2, difference: 5, note: 'جرد');
      expect(more.dataOrNull, before + 5);
      final less = await h.editor.adjustStock(2, difference: -3, note: 'تالف');
      expect(less.dataOrNull, before + 2);
      expect((await h.editor.latest(2)).dataOrNull!.stockQuantity, before + 2);
    });

    test('replaces the recognition texts; none again', () async {
      final set = await h.editor.setRecognitionTexts(9, ['Filtek', '7018A2']);
      expect(set.dataOrNull!.recognitionTexts, ['Filtek', '7018A2']);
      expect(set.dataOrNull!.warnings, isEmpty);
      expect((await h.editor.latest(9)).dataOrNull!.recognitionTexts, [
        'Filtek',
        '7018A2',
      ]);
      final none = await h.editor.setRecognitionTexts(9, const []);
      expect(none.dataOrNull!.recognitionTexts, isEmpty);
    });

    test('a text another product has is saved with a warning, which is not '
        'kept', () async {
      await h.editor.setRecognitionTexts(9, ['Filtek']);
      final set = await h.editor.setRecognitionTexts(13, ['FILTEK']);
      expect(set.dataOrNull!.recognitionTexts, ['FILTEK']);
      expect(set.dataOrNull!.warnings.single, contains('FILTEK'));
      expect((await h.editor.latest(13)).dataOrNull!.warnings, isEmpty);
    });

    test('more than five texts are refused', () async {
      final result = await h.editor.setRecognitionTexts(9, [
        for (var i = 0; i < 6; i++) 'TEXT$i',
      ]);
      final error = (result as Failure<ProductModel>).error;
      expect(error.code, ApiCodes.validationFailed);
      expect(error.fieldErrors['recognition_texts'], isNotEmpty);
    });

    test('a text shorter than 2 or longer than 100 is refused by its '
        'number', () async {
      for (final bad in ['X', 'X' * 101]) {
        final result = await h.editor.setRecognitionTexts(9, ['Filtek', bad]);
        final error = (result as Failure<ProductModel>).error;
        expect(error.fieldErrors['recognition_texts.1'], isNotEmpty);
      }
      expect((await h.editor.latest(9)).dataOrNull!.recognitionTexts, isEmpty);
    });

    test('403 for a worker; offline is a network error', () async {
      h.setAdmin(admin: false);
      final barcode = await h.editor.setBarcode(2, 'X');
      final stock = await h.editor.adjustStock(2, difference: 1, note: 'جرد');
      final texts = await h.editor.setRecognitionTexts(2, ['X']);
      expect((texts as Failure<ProductModel>).error.code, ApiCodes.forbidden);
      expect((barcode as Failure<ProductModel>).error.code, ApiCodes.forbidden);
      expect((stock as Failure<int>).error.code, ApiCodes.forbidden);
      h.setOffline(offline: true);
      final offline = await h.editor.adjustStock(2, difference: 1, note: 'جرد');
      expect((offline as Failure<int>).error.type, ApiErrorType.network);
    });
  });
}
