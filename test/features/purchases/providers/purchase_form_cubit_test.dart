import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/data/models/product_search_item_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/purchase_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchase_request.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchases_query_request.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_form/purchase_form_cubit.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/unit_products.dart';

PurchaseFormEditing _editing(PurchaseFormCubit c) =>
    c.state as PurchaseFormEditing;

final _composite = KnownProductHit(fakeCatalog.firstWhere((p) => p.id == 1));

/// Keeps the bodies the form sends.
final class _Recording implements PurchasesRepo {
  final _inner = FakePurchasesRepo(latency: Duration.zero);
  final List<PurchaseRequest> sent = [];

  @override
  Future<ApiResult<PurchaseModel>> create(PurchaseRequest request) {
    sent.add(request);
    return _inner.create(request);
  }

  @override
  Future<ApiResult<PageData<PurchaseModel>>> purchases(
    PurchasesQueryRequest query,
  ) => _inner.purchases(query);

  @override
  Future<ApiResult<PurchaseModel>> purchase(int id) => _inner.purchase(id);
}

void main() {
  late FakePurchasesRepo repo;
  var admin = true;
  setUp(() {
    admin = true;
    repo = FakePurchasesRepo(latency: Duration.zero, isAdmin: () => admin);
  });

  PurchaseFormCubit build() => PurchaseFormCubit(repo);

  /// A valid form: supplier, one product line with quantity and cost.
  void fill(PurchaseFormCubit c) {
    c
      ..edit(
        PurchaseDraft.supplierField,
        (v) => v.copyWith(supplierName: 'مستودع حلب'),
      )
      ..addProduct(_composite);
    final key = _editing(c).values.lines.single.key;
    c
      ..editLine(
        key,
        PurchaseDraft.quantityField,
        (l) => l.copyWith(quantity: '12'),
      )
      ..editLine(
        key,
        PurchaseDraft.unitCostField,
        (l) => l.copyWith(unitCost: '0.55'),
      );
  }

  test('starts empty in the given currency, update cost on, not dirty', () {
    final c = PurchaseFormCubit(repo, startCurrency: Currency.syp);
    final s = _editing(c);
    expect(s.values.currency, Currency.syp);
    expect(s.values.updateCostPrice, isTrue);
    expect(s.values.lines, isEmpty);
    expect(s.isDirty, isFalse);
  });

  test('a found product is a line named by its category; quantity 1', () {
    final c = build()..addProduct(_composite);
    final line = _editing(c).values.lines.single;
    expect(line.productId, 1);
    expect(line.name, _composite.name);
    expect(line.quantity, '1');
    expect(line.labels, _composite.product.priceLabels);
    expect(_editing(c).isDirty, isTrue);
  });

  test(
    'a product with units starts in pieces and is bought in boxes',
    () async {
      repo = FakePurchasesRepo(catalog: [unitProduct], latency: Duration.zero);
      final c = build();
      fill(c);
      c.removeLine(_editing(c).values.lines.single.key);
      c.addProduct(KnownProductHit(unitProduct));
      final line = _editing(c).values.lines.single;
      expect(line.unit?.name, 'قطعة');
      c
        ..editLine(
          line.key,
          PurchaseDraft.unitField,
          (l) => l.copyWith(unitId: 2),
        )
        ..editLine(
          line.key,
          PurchaseDraft.quantityField,
          (l) => l.copyWith(quantity: '3'),
        )
        ..editLine(
          line.key,
          PurchaseDraft.unitCostField,
          (l) => l.copyWith(unitCost: '40'),
        );
      await c.submit();
      final saved = (c.state as PurchaseFormSaved).purchase;
      expect(saved.items.single.unitName, 'علبة');
      expect(saved.items.single.quantity, 3);
      expect(saved.totalQuantity, 30);
      expect(saved.items.single.stockQuantityNow, 73);
    },
  );

  test('a search-only product and a barcode line get the generic names', () {
    final item = ProductSearchItemModel.fromJson(const {
      'id': 9,
      'name': 'منتج',
      'product_code': 'X-9',
      'stock_quantity': 3,
      'price': {'tier': 'first', 'tier_label': 'x', 'usd': 1, 'syp': 130},
    });
    final c = build()
      ..addProduct(SearchOnlyHit(item))
      ..addBarcode(' 6291000000356 ')
      ..addBarcode('  ');
    final [a, b] = _editing(c).values.lines;
    expect(a.labels, PriceLabelSet.fallback);
    expect(b.barcode, '6291000000356');
    expect(b.productId, isNull);
    expect(b.labels, PriceLabelSet.fallback);
    expect(a.key, isNot(b.key));
  });

  blocTest<PurchaseFormCubit, PurchaseFormState>(
    'save with nothing typed: supplier and lines are required, nothing sent',
    build: build,
    act: (c) => c.submit(),
    expect: () => [
      isA<PurchaseFormEditing>().having((s) => s.fieldErrors, 'errors', {
        PurchaseDraft.supplierField: [PurchaseDraftError.supplierRequired],
        PurchaseDraft.itemsField: [PurchaseDraftError.itemsRequired],
      }),
    ],
  );

  test('typing in a field clears only its error; removing a line clears '
      'line errors', () async {
    final c = build()
      ..addProduct(_composite)
      ..addProduct(_composite);
    await c.submit();
    expect(_editing(c).fieldErrors.keys, {
      PurchaseDraft.supplierField,
      'items.0.unit_cost',
      'items.1.unit_cost',
    });
    final [first, second] = _editing(c).values.lines;
    c.editLine(
      second.key,
      PurchaseDraft.unitCostField,
      (l) => l.copyWith(unitCost: '2'),
    );
    expect(_editing(c).fieldErrors.keys, {
      PurchaseDraft.supplierField,
      'items.0.unit_cost',
    });
    c.removeLine(first.key);
    expect(_editing(c).fieldErrors.keys, {PurchaseDraft.supplierField});
    expect(_editing(c).values.lines.single.key, second.key);
  });

  test('saved: the purchase comes back with its lines', () async {
    final c = build();
    fill(c);
    await c.submit();
    final saved = c.state as PurchaseFormSaved;
    expect(saved.purchase.supplierName, 'مستودع حلب');
    expect(saved.purchase.items.single.quantity, 12);
    expect(saved.purchase.items.single.productId, 1);
  });

  blocTest<PurchaseFormCubit, PurchaseFormState>(
    'submitting, then saved',
    build: build,
    act: (c) {
      fill(c);
      return c.submit();
    },
    skip: 4,
    expect: () => [
      isA<PurchaseFormEditing>().having((s) => s.submitting, 'busy', isTrue),
      isA<PurchaseFormSaved>(),
    ],
  );

  test(
    'empty new prices are not sent (the prices stay); a typed one is',
    () async {
      final recording = _Recording();
      final c = PurchaseFormCubit(recording);
      fill(c);
      c.addProduct(_composite);
      final key = _editing(c).values.lines.last.key;
      c
        ..editLine(
          key,
          PurchaseDraft.unitCostField,
          (l) => l.copyWith(unitCost: '2'),
        )
        ..editLine(
          key,
          PurchaseDraft.secondPriceField,
          (l) => l.copyWith(secondPrice: '14.5'),
        );
      await c.submit();
      expect(c.state, isA<PurchaseFormSaved>());
      final [empty, typed] = recording.sent.single.toJson()['items']! as List;
      expect(empty, isNot(contains('first_price')));
      expect(empty, isNot(contains('second_price')));
      expect(typed, isNot(contains('first_price')));
      expect((typed as Map)['second_price'], 14.5);
    },
  );

  test('a new price typed as zero is refused before sending', () async {
    final recording = _Recording();
    final c = PurchaseFormCubit(recording);
    fill(c);
    final key = _editing(c).values.lines.single.key;
    c.editLine(
      key,
      PurchaseDraft.firstPriceField,
      (l) => l.copyWith(firstPrice: '0'),
    );
    await c.submit();
    expect(recording.sent, isEmpty);
    expect(_editing(c).fieldErrors, {
      'items.0.first_price': [PurchaseDraftError.priceNotPositive],
    });
  });

  test('an unknown barcode: the server message on that line', () async {
    final c = build();
    fill(c);
    c.addBarcode('0000000000000');
    final key = _editing(c).values.lines.last.key;
    c.editLine(
      key,
      PurchaseDraft.unitCostField,
      (l) => l.copyWith(unitCost: '3'),
    );
    await c.submit();
    final s = _editing(c);
    expect(s.submitting, isFalse);
    expect(s.error, isNull);
    expect(s.fieldErrors['items.1.barcode'], [
      'لا يوجد منتج بهذا الباركود. ضيف المنتج أولاً.',
    ]);
  });

  test('a worker: the 403 is a form error, never retried', () async {
    admin = false;
    final c = build();
    fill(c);
    await c.submit();
    final s = _editing(c);
    expect(s.error?.code, ApiCodes.forbidden);
    expect(s.fieldErrors, isEmpty);
  });

  test('offline: a network error to show, the values kept', () async {
    repo.offline = true;
    final c = build();
    fill(c);
    await c.submit();
    final s = _editing(c);
    expect(s.error?.type, ApiErrorType.network);
    expect(s.values.lines.single.unitCost, '0.55');
  });

  test('nothing changes while saving', () async {
    final slow = FakePurchasesRepo(latency: const Duration(milliseconds: 20));
    final c = PurchaseFormCubit(slow);
    fill(c);
    final saving = c.submit();
    c
      ..addBarcode('123456')
      ..setCurrency(Currency.syp);
    final s = _editing(c);
    expect(s.submitting, isTrue);
    expect(s.values.lines, hasLength(1));
    expect(s.values.currency, Currency.usd);
    await saving;
  });
}
