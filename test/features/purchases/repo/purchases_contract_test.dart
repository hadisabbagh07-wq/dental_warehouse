import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchase_request.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchases_query_request.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo_impl.dart';
import 'package:dental_warehouse/features/purchases/web_services/purchases_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dio_for.dart';
import '../../../helpers/unit_products.dart';
import 'fake_laravel_purchases.dart';

typedef PurchasesHarness = ({
  PurchasesRepo repo,
  void Function({required bool admin}) setAdmin,
  void Function({required bool offline}) setOffline,
});

ApiError _err<T>(ApiResult<T> r) => switch (r) {
  Failure(:final error) => error,
  Success() => throw StateError('expected a failure'),
};

void main() {
  runPurchasesContract('FakePurchasesRepo', () {
    var isAdmin = true;
    final repo = FakePurchasesRepo(
      latency: Duration.zero,
      isAdmin: () => isAdmin,
    );
    return (
      repo: repo,
      setAdmin: ({required bool admin}) => isAdmin = admin,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  runPurchasesContract('PurchasesRepoImpl', () {
    final server = FakeLaravelPurchases();
    return (
      repo: PurchasesRepoImpl(PurchasesWebServices(dioFor(server))),
      setAdmin: ({required admin}) => server.admin = admin,
      setOffline: ({required offline}) => server.offline = offline,
    );
  });

  test('a line sends its unit; a box barcode is a box', () async {
    final server = FakeLaravelPurchases(catalog: [unitProduct]);
    final repo = PurchasesRepoImpl(PurchasesWebServices(dioFor(server)));
    PurchaseLineRequest line({int? unit, String? barcode}) =>
        PurchaseLineRequest(
          productId: barcode == null ? 1 : null,
          productUnitId: unit,
          barcode: barcode,
          quantity: 2,
          unitCost: MoneyValue.parse('40', Currency.usd),
        );
    Future<ApiResult<PurchaseModel>> create(PurchaseLineRequest line) =>
        repo.create(
          PurchaseRequest(
            supplierName: 'x',
            currency: MoneyCurrency.usd,
            items: [line],
          ),
        );
    final carton = (await create(line(unit: 3))).dataOrNull!;
    final [sent as Map<String, Object?>] =
        (server.requests.single.data! as Map)['items'] as List;
    expect(sent['product_unit_id'], 3);
    expect(carton.items.single.unitName, 'كرتونة');
    expect(carton.totalQuantity, 80);
    final box = (await create(line(barcode: '6291000009016'))).dataOrNull!;
    expect(box.items.single.unitName, 'علبة');
    expect(_err(await create(line(unit: 77))).fieldErrors.keys, [
      'items.0.product_unit_id',
    ]);
  });

  test(
    'PurchasesRepoImpl sends one POST /purchases with the Laravel body',
    () async {
      final server = FakeLaravelPurchases();
      await PurchasesRepoImpl(PurchasesWebServices(dioFor(server))).create(
        PurchaseRequest(
          supplierName: 'شركة الأمل',
          purchasedAt: DateTime(2026, 12, 17),
          currency: MoneyCurrency.usd,
          items: [
            PurchaseLineRequest(
              productId: 1,
              quantity: 100,
              unitCost: MoneyValue.parse('0.55', Currency.usd),
            ),
            PurchaseLineRequest(
              barcode: _barcode,
              quantity: 10,
              unitCost: MoneyValue.parse('10.5', Currency.usd),
              firstPrice: MoneyValue.parse('16', Currency.usd),
            ),
          ],
        ),
      );
      final request = server.requests.single;
      expect(request.method, 'POST');
      expect(request.path, endsWith('/purchases'));
      expect(request.data, {
        'supplier_name': 'شركة الأمل',
        'purchased_at': '2026-12-17',
        'currency': 'usd',
        'update_cost_price': true,
        'items': [
          {'product_id': 1, 'quantity': 100, 'unit_cost': 0.55},
          {
            'barcode': _barcode,
            'quantity': 10,
            'unit_cost': 10.5,
            'first_price': 16,
          },
        ],
      });
    },
  );

  test('PurchasesRepoImpl sends the search and the page', () async {
    final server = FakeLaravelPurchases();
    await PurchasesRepoImpl(PurchasesWebServices(dioFor(server)))
        .purchases(const PurchasesQueryRequest(search: ' A-77 ', page: 2));
    expect(server.requests.single.uri.queryParameters, {
      'search': 'A-77',
      'page': '2',
      'per_page': '15',
    });
  });
}

/// A product in the fake catalog that has a barcode.
final String _barcode = fakeCatalog.firstWhere((p) => p.id == 61).barcode!;

PurchaseLineRequest _line({
  int? productId = 1,
  String? barcode,
  String cost = '2',
}) => PurchaseLineRequest(
  productId: barcode == null ? productId : null,
  barcode: barcode,
  quantity: 5,
  unitCost: MoneyValue.parse(cost, Currency.usd),
);

PurchaseRequest _purchase(List<PurchaseLineRequest> items) => PurchaseRequest(
  supplierName: 'مستودع حلب',
  supplierInvoiceNumber: 'H-1',
  currency: MoneyCurrency.usd,
  items: items,
);

void runPurchasesContract(String name, PurchasesHarness Function() create) {
  group('$name contract', () {
    late PurchasesHarness h;
    setUp(() => h = create());

    Future<List<String>> numbers(PurchasesQueryRequest q) async => [
      for (final p in (await h.repo.purchases(q)).dataOrNull!.items)
        p.purchaseNumber,
    ];

    test('newest first, rows without lines', () async {
      final page = (await h.repo.purchases(const PurchasesQueryRequest()))
          .dataOrNull!;
      expect(page.items.map((p) => p.id), [3, 2, 1]);
      expect(page.items.every((p) => p.items.isEmpty), isTrue);
      expect(page.items.first.itemsCount, 1);
      expect(page.items.first.totalQuantity, 24);
      expect(page.pagination.total, 3);
    });

    test('search: purchase number, supplier, supplier invoice', () async {
      expect(await numbers(const PurchasesQueryRequest(search: 'A-7781')), [
        'PUR-202612-00001',
      ]);
      expect(await numbers(const PurchasesQueryRequest(search: 'الشام')), [
        'PUR-202612-00003',
      ]);
      expect(await numbers(const PurchasesQueryRequest(search: '00002')), [
        'PUR-202612-00002',
      ]);
      expect(
        await numbers(const PurchasesQueryRequest(search: 'zzz')),
        isEmpty,
      );
    });

    test('pages', () async {
      final second = (await h.repo.purchases(
        const PurchasesQueryRequest(page: 2, perPage: 2),
      )).dataOrNull!;
      expect(second.items.map((p) => p.id), [1]);
      expect(second.pagination.hasMore, isFalse);
    });

    test('one purchase with its lines and stock now; a cancelled one says '
        'who', () async {
      final p = (await h.repo.purchase(1)).dataOrNull!;
      expect(p.supplierInvoiceNumber, 'A-7781');
      expect(p.items.map((i) => i.quantity), [100, 10]);
      expect(p.items.first.stockQuantityNow, 140);
      final cancelled = (await h.repo.purchase(2)).dataOrNull!;
      expect(cancelled.status, PurchaseStatus.cancelled);
      expect(cancelled.cancelledBy, isNotNull);
    });

    test('a missing purchase is not_found', () async {
      final error = _err(await h.repo.purchase(999));
      expect(error.type, ApiErrorType.notFound);
      expect(error.code, ApiCodes.notFound);
    });

    test('a worker gets 403 forbidden', () async {
      h.setAdmin(admin: false);
      expect(
        _err(await h.repo.purchases(const PurchasesQueryRequest())).code,
        ApiCodes.forbidden,
      );
      expect(_err(await h.repo.purchase(1)).code, ApiCodes.forbidden);
    });

    test('create: the new purchase comes back with its lines and stock now, '
        'and heads the list', () async {
      final p = (await h.repo.create(
        _purchase([_line(), _line(barcode: _barcode)]),
      )).dataOrNull!;
      expect(p.id, 4);
      expect(p.supplierName, 'مستودع حلب');
      expect(p.supplierInvoiceNumber, 'H-1');
      expect(p.status, PurchaseStatus.finalized);
      expect(p.items.map((i) => i.productId), [1, 61]);
      final stock = fakeCatalog.firstWhere((p) => p.id == 1).stockQuantity;
      expect(p.items.first.stockQuantityNow, stock + 5);
      final list = (await h.repo.purchases(const PurchasesQueryRequest()))
          .dataOrNull!;
      expect(list.items.first.id, 4);
    });

    test('create: no lines and a zero cost are 422 on their fields', () async {
      final empty = _err(await h.repo.create(_purchase([])));
      expect(empty.type, ApiErrorType.validation);
      expect(empty.code, ApiCodes.validationFailed);
      expect(empty.errorsFor('items'), isNotEmpty);
      final cost = _err(await h.repo.create(_purchase([_line(cost: '0')])));
      expect(cost.errorsFor('items.0.unit_cost'), isNotEmpty);
    });

    test(
      'create: an unknown barcode is 404 product_not_found on its line',
      () async {
        final error = _err(
          await h.repo.create(
            _purchase([_line(), _line(barcode: '0000000000000')]),
          ),
        );
        expect(error.type, ApiErrorType.notFound);
        expect(error.code, ApiCodes.productNotFound);
        expect(error.errorsFor('items.1.barcode'), [
          'لا يوجد منتج بهذا الباركود. ضيف المنتج أولاً.',
        ]);
      },
    );

    test('create: a worker gets 403', () async {
      h.setAdmin(admin: false);
      expect(
        _err(await h.repo.create(_purchase([_line()]))).code,
        ApiCodes.forbidden,
      );
    });

    test('offline is a network error', () async {
      h.setOffline(offline: true);
      expect(
        _err(await h.repo.purchases(const PurchasesQueryRequest())).type,
        ApiErrorType.network,
      );
    });
  });
}
