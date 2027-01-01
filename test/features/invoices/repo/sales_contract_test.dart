import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_scan_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo_impl.dart';
import 'package:dental_warehouse/features/invoices/web_services/sales_web_services.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dio_for.dart';
import '../../../helpers/max_discount.dart';
import '../../../helpers/missing_prices.dart';
import '../../../helpers/unit_products.dart';
import 'fake_laravel_sales.dart';

final worker = AppUserModel(
  id: const UserId(1),
  name: 'سامر',
  email: 'worker@demo.local',
  role: Role.worker,
  permissions: defaultPermissionsFor(Role.worker),
);

final admin = AppUserModel(
  id: const UserId(2),
  name: 'ريم',
  email: 'admin@demo.local',
  role: Role.admin,
  permissions: defaultPermissionsFor(Role.admin),
);

/// The four interfaces, all served by one repo.
typedef SalesHarness = ({
  SaleDraftRepo sale,
  InvoiceReader reader,
  ReturnsRepo returns,
  DebtsRepo debts,

  /// Barcodes the server is not sure about.
  Map<String, List<int>> unsure,
  void Function(AppUserModel user) signIn,
  void Function({required bool offline}) setOffline,

  /// Moves the clock of the fake server.
  void Function(Duration by) wait,
});

/// Product 1: 40 in stock, barcode 6291000000013, doctor 45 USD /
/// 5,990 SYP, student 40 USD / 5,320 SYP.
const _p1 = 1;
const _p1Barcode = '6291000000013';
const _doctor = CustomerId(2);
const _student = CustomerId(3);

MoneyValue _usd(String v) => MoneyValue.parse(v, Currency.usd);
MoneyValue _syp(String v) => MoneyValue.parse(v, Currency.syp);

SalesHarness _harness({required bool overHttp, List<ProductModel>? catalog}) {
  var user = worker;
  var now = DateTime.utc(2026, 12, 13, 9);
  final fake = FakeSalesRepo(
    user: () => user,
    catalog: catalog,
    now: () => now,
    latency: Duration.zero,
  );
  final server = FakeLaravelSales(fake);
  final impl = overHttp
      ? SalesRepoImpl(
          SalesWebServices(dioFor(server)),
          cachedProducts: catalog == null ? null : () => catalog,
        )
      : null;
  return (
    sale: impl ?? fake,
    reader: impl ?? fake,
    returns: impl ?? fake,
    debts: impl ?? fake,
    unsure: fake.unsureBarcodes,
    signIn: (u) => user = u,
    setOffline: ({required offline}) =>
        overHttp ? server.offline = offline : fake.offline = offline,
    wait: (by) => now = now.add(by),
  );
}

T _ok<T>(ApiResult<T> result) {
  if (result case Failure(:final error)) {
    fail('Expected success, got ${error.type} ${error.code}');
  }
  return result.dataOrNull as T;
}

ApiError _err(ApiResult<Object?> result) =>
    result.errorOrNull ?? (throw TestFailure('Expected a failure'));

void main() {
  runSalesContract('FakeSalesRepo', () => _harness(overHttp: false));
  runSalesContract('SalesRepoImpl', () => _harness(overHttp: true));
  runLinePricesContract('FakeSalesRepo', () => _harness(overHttp: false));
  runLinePricesContract('SalesRepoImpl', () => _harness(overHttp: true));
  runScanContract('FakeSalesRepo', () => _harness(overHttp: false));
  runScanContract('SalesRepoImpl', () => _harness(overHttp: true));
  for (final (name, overHttp) in [
    ('FakeSalesRepo', false),
    ('SalesRepoImpl', true),
  ]) {
    runMissingPricesContract(
      name,
      () => _harness(overHttp: overHttp, catalog: missingPriceProducts),
    );
    runUnitsContract(
      name,
      () => _harness(overHttp: overHttp, catalog: [unitProduct]),
    );
    runMinPriceContract(
      name,
      () => _harness(overHttp: overHttp, catalog: [maxDiscountProduct]),
    );
  }
}

/// Selling, switching and returning units (v15). The product: pieces (unit
/// 1), a box of 10 (2) and a carton of 40 (3) with no second price; 43
/// pieces in stock.
void runUnitsContract(String name, SalesHarness Function() create) {
  group('$name contract, units', () {
    late SalesHarness h;
    late int draft;

    setUp(() async {
      h = create();
      draft = _ok(await h.sale.open(const OpenDraftRequest())).id;
    });

    Future<InvoiceModel> add(int? unit, [int quantity = 1]) async {
      final added = await h.sale.addItem(
        draft,
        AddItemRequest.product(1, quantity: quantity, productUnitId: unit),
      );
      final InvoiceModel invoice = _ok(added);
      return invoice;
    }

    test('without a unit: the base one; each unit has its own line', () async {
      await add(null);
      final invoice = await add(2, 2);
      final [piece, box] = invoice.items;
      expect(
        (piece.productUnitId, piece.unitName, piece.quantity),
        (1, 'قطعة', 1),
      );
      expect(
        (box.productUnitId, box.unitName, box.unitFactor),
        (2, 'علبة', 10),
      );
      expect(box.adjustedUnitPrice.usd, _usd('90'));
      expect(box.baseQuantity, 20);
      expect(box.sells(1, unitProduct.unit(2)), isTrue);
      expect(box.sells(1, unitProduct.unit(1)), isFalse);
      expect((await add(2)).items.last.quantity, 3);
    });

    test('the barcode of the box adds a box', () async {
      final scan = _ok(await h.sale.scan(draft, '6291000009016'));
      expect(scan.invoice.items.single.unitName, 'علبة');
    });

    test('the stock is counted in pieces', () async {
      await add(2, 4);
      final error = _err(
        await h.sale.addItem(
          draft,
          const AddItemRequest.product(1, quantity: 1, productUnitId: 2),
        ),
      );
      expect(error.code, ApiCodes.insufficientStock);
      expect((await add(1, 3)).items, hasLength(2));
    });

    test('a line switches to another unit at its list price', () async {
      final line = (await add(1)).items.single;
      final switched = _ok(await h.sale.changeLineUnit(draft, line.id, 2));
      expect(switched.items.single.unitName, 'علبة');
      expect(switched.items.single.adjustedUnitPrice.usd, _usd('90'));
    });

    test('a unit that has its own line is refused, with the reason', () async {
      final line = (await add(1)).items.single;
      await add(2);
      final error = _err(await h.sale.changeLineUnit(draft, line.id, 2));
      expect(error.code, ApiCodes.unitAlreadyInInvoice);
      expect(error.message, isNotEmpty);
    });

    test('a final invoice keeps its units; returned boxes come back as '
        'boxes', () async {
      final line = (await add(2, 2)).items.single;
      _ok(
        await h.sale.finalize(
          draft,
          const FinalizeRequest(
            paymentMode: PaymentMode.full,
            paymentCurrency: MoneyCurrency.usd,
          ),
        ),
      );
      final error = _err(await h.sale.changeLineUnit(draft, line.id, 1));
      expect(error.code, ApiCodes.unitDraftOnly);
      h.signIn(admin);
      final done = _ok(await h.returns.returnItem(draft, line.id, quantity: 1));
      expect(done.returned.items.single.unitName, 'علبة');
      expect(done.returned.items.single.quantity, 1);
    });

    test('debts: final invoices with something still owed', () async {
      h.signIn(admin);
      final all = _ok(await h.reader.invoices(const InvoicesQueryRequest()));
      final debts = _ok(
        await h.reader.invoices(
          const InvoicesQueryRequest(
            status: InvoiceStatus.finalized,
            paymentStatus: InvoicesQueryRequest.debts,
          ),
        ),
      );
      expect(debts.pagination.total, lessThan(all.pagination.total));
      expect(debts.items, isNotEmpty);
      for (final i in debts.items) {
        expect(i.payment.due.usd.isZero, isFalse);
      }
    });
  });
}

/// `POST /invoices/{id}/scan` and `/scan/{scan_id}/confirm`.
void runScanContract(String name, SalesHarness Function() create) {
  group('$name contract, scan', () {
    late SalesHarness h;
    late int draft;

    setUp(() async {
      h = create();
      draft = _ok(await h.sale.open(const OpenDraftRequest())).id;
    });

    test('a known barcode adds one; again, one more on the same line, which '
        'keeps its price', () async {
      final first = _ok(await h.sale.scan(draft, _p1Barcode));
      expect(first.result, SaleScanResult.autoAdded);
      final line = first.invoice.items.single;
      expect((line.productId, line.quantity), (_p1, 1));
      expect(line.priceTier, PriceTier.first);
      _ok(await h.sale.changeLineTier(draft, line.id, PriceTier.second));
      final again = _ok(await h.sale.scan(draft, _p1Barcode));
      final now = again.invoice.items.single;
      expect(now.quantity, 2);
      expect(now.priceTier, PriceTier.second);
    });

    test('unknown, or more than the stock: refused, nothing added', () async {
      final unknown = _err(await h.sale.scan(draft, '4006381333931'));
      expect(unknown.type, ApiErrorType.notFound);
      expect(unknown.code, ApiCodes.productNotFound);
      _ok(
        await h.sale.addItem(
          draft,
          const AddItemRequest.product(_p1, quantity: 40),
        ),
      );
      final error = _err(await h.sale.scan(draft, _p1Barcode));
      expect(error.code, ApiCodes.insufficientStock);
      expect(_ok(await h.sale.draft(draft)).items.single.quantity, 40);
    });

    test('not sure: nothing added until one is confirmed, once', () async {
      h.unsure['111'] = [1, 3];
      final answer = _ok(await h.sale.scan(draft, '111'));
      expect(answer.result, SaleScanResult.needsConfirmation);
      expect([for (final c in answer.candidates) c.productId], [1, 3]);
      expect(answer.invoice.items, isEmpty);
      const pick = ConfirmScanRequest(
        productId: 3,
        priceTier: PriceTier.second,
      );
      final line = _ok(await h.sale.confirmScan(draft, answer.scanId!, pick))
          .items
          .single;
      expect((line.productId, line.priceTier), (3, PriceTier.second));
      expect(
        _err(await h.sale.confirmScan(draft, answer.scanId!, pick)).code,
        ApiCodes.scanAlreadyHandled,
      );
      expect(
        _err(await h.sale.confirmScan(draft, 999, pick)).code,
        ApiCodes.notFound,
      );
    });

    test('a draft that is gone', () async {
      final error = _err(await h.sale.scan(999, _p1Barcode));
      expect(error.code, ApiCodes.draftNotFound);
    });
  });
}

/// v14: a price under the product's lowest price is refused (ADR-0008).
void runMinPriceContract(String name, SalesHarness Function() create) {
  test('$name contract: a price under the lowest allowed is refused, the '
      'lowest itself is not', () async {
    final h = create()..signIn(admin);
    final draft = _ok(await h.sale.open(const OpenDraftRequest())).id;
    final line = _ok(
      await h.sale.addItem(
        draft,
        AddItemRequest.product(maxDiscountProduct.id, quantity: 1),
      ),
    ).items.single;
    Future<ApiResult<InvoiceModel>> edit(int syp) => h.sale.editPrices(
      draft,
      EditPricesRequest(
        currency: MoneyCurrency.syp,
        items: [
          EditedPriceRequest(
            id: line.id,
            adjustedUnitPrice: MoneyValue.parse(syp, Currency.syp),
          ),
        ],
      ),
    );
    final error = _err(await edit(5389));
    expect(error.type, ApiErrorType.validation);
    expect(error.code, ApiCodes.belowMinPrice);
    expect(error.message, isNotEmpty);
    expect(
      _ok(await edit(5390)).items.single.adjustedUnitPrice.syp,
      MoneyValue.parse(5390, Currency.syp),
    );
  });
}

/// v14: a tier in `missing_prices` cannot be sold (ADR-0008).
void runMissingPricesContract(String name, SalesHarness Function() create) {
  group('$name contract, missing prices', () {
    late SalesHarness h;
    late int draft;

    setUp(() async {
      h = create();
      draft = _ok(await h.sale.open(const OpenDraftRequest())).id;
    });

    Future<ApiResult<InvoiceModel>> add(ProductModel p, [PriceTier? tier]) =>
        h.sale.addItem(
          draft,
          AddItemRequest.product(p.id, quantity: 1, priceTier: tier),
        );

    test('a line can start on the second price', () async {
      final line = _ok(await add(firstMissing, PriceTier.second)).items.single;
      expect(line.priceTier, PriceTier.second);
      expect(line.adjustedUnitPrice, firstMissing.prices.second);
      expect(line.missingPrices, {PriceTier.first});
    });

    test('selling at a missing price is refused', () async {
      expect(_err(await add(firstMissing)).code, ApiCodes.priceMissing);
      expect(
        _err(await add(bothMissing, PriceTier.second)).code,
        ApiCodes.priceMissing,
      );
      final line = _ok(await add(secondMissing)).items.single;
      final error = _err(
        await h.sale.changeLineTier(draft, line.id, PriceTier.second),
      );
      expect(error.type, ApiErrorType.validation);
      expect(error.code, ApiCodes.priceMissing);
      expect(error.message, isNotEmpty);
      expect(
        _ok(await h.sale.draft(draft)).items.single.priceTier,
        PriceTier.first,
      );
    });
  });
}

void runSalesContract(String name, SalesHarness Function() create) {
  group('$name contract', () {
    late SalesHarness h;

    setUp(() => h = create());

    Future<InvoiceModel> draftWith({
      CustomerId? customer = _doctor,
      int quantity = 2,
    }) async {
      final draft = _ok(
        await h.sale.open(OpenDraftRequest(customerId: customer?.value)),
      );
      return _ok<InvoiceModel>(
        await h.sale.addItem(
          draft.id,
          AddItemRequest.product(_p1, quantity: quantity),
        ),
      );
    }

    Future<InvoiceModel> finalInvoice({
      PaymentMode mode = PaymentMode.full,
      CustomerId? customer = _doctor,
    }) async {
      final draft = await draftWith(customer: customer);
      return _ok<InvoiceModel>(
        await h.sale.finalize(
          draft.id,
          FinalizeRequest(
            paymentMode: mode,
            paymentCurrency: MoneyCurrency.syp,
          ),
        ),
      );
    }

    group('sale draft', () {
      test('opens for the customer, empty', () async {
        final draft = _ok(
          await h.sale.open(OpenDraftRequest(customerId: _student.value)),
        );
        expect(draft.status, InvoiceStatus.draft);
        expect(draft.customer?.id, _student);
        expect(draft.items, isEmpty);
        expect(draft.totals.adjusted.syp.isZero, isTrue);
      });

      test(
        'a line starts on the first price, whoever the customer is',
        () async {
          for (final customer in [null, _doctor, _student]) {
            final draft = await draftWith(customer: customer);
            final line = draft.items.single;
            expect(line.priceTier, PriceTier.first);
            expect(line.categoryKey, 'dental');
            expect(line.adjustedUnitPrice.usd, _usd('45'));
          }
        },
      );

      test('add by id: the server prices the line and totals', () async {
        final draft = await draftWith();
        final line = draft.items.single;
        expect(line.productId, _p1);
        expect(line.adjustedUnitPrice.usd, _usd('45'));
        expect(line.realUnitPrice, isNull);
        expect(draft.totals.real, isNull);
        expect(line.adjustedLineTotal.syp, _syp('11980'));
        expect(draft.totals.adjusted, line.adjustedLineTotal);
        expect(draft.payment.due, draft.totals.adjusted);
      });

      test('add by barcode, and the same product again merges', () async {
        final draft = await draftWith(quantity: 1);
        final again = _ok(
          await h.sale.addItem(
            draft.id,
            const AddItemRequest.barcode(_p1Barcode, quantity: 2),
          ),
        );
        expect(again.items.single.quantity, 3);
      });

      test('more than the stock is insufficient_stock on quantity', () async {
        final draft = _ok(await h.sale.open(const OpenDraftRequest()));
        final error = _err(
          await h.sale.addItem(
            draft.id,
            const AddItemRequest.product(_p1, quantity: 41),
          ),
        );
        expect(error.type, ApiErrorType.validation);
        expect(error.code, ApiCodes.insufficientStock);
        expect(error.fieldErrors.keys, contains('quantity'));
      });

      test('an unknown product is product_not_found', () async {
        final draft = _ok(await h.sale.open(const OpenDraftRequest()));
        final error = _err(
          await h.sale.addItem(
            draft.id,
            const AddItemRequest.product(9999, quantity: 1),
          ),
        );
        expect(error.type, ApiErrorType.notFound);
        expect(error.code, ApiCodes.productNotFound);
      });

      test('change a quantity, then remove the line', () async {
        final draft = await draftWith();
        final item = draft.items.single.id;
        final changed = _ok(await h.sale.changeQuantity(draft.id, item, 5));
        expect(changed.items.single.quantity, 5);
        final removed = _ok(await h.sale.removeItem(draft.id, item));
        expect(removed.items, isEmpty);
      });

      test('change the customer and notes', () async {
        final draft = await draftWith(customer: null);
        final changed = _ok(
          await h.sale.update(
            draft.id,
            UpdateDraftRequest(customerId: _student.value, notes: 'تسليم بكرا'),
          ),
        );
        expect(changed.customer?.id, _student);
        expect(changed.notes, 'تسليم بكرا');
      });

      test('a worker editing prices gets 403 forbidden', () async {
        final draft = await draftWith();
        final error = _err(
          await h.sale.editPrices(
            draft.id,
            EditPricesRequest(
              currency: MoneyCurrency.syp,
              items: [
                EditedPriceRequest(
                  id: draft.items.single.id,
                  adjustedUnitPrice: _syp('5600'),
                ),
              ],
            ),
          ),
        );
        expect(error.type, ApiErrorType.permission);
        expect(error.statusCode, 403);
        expect(error.code, ApiCodes.forbidden);
      });

      test(
        'an admin edits a price; far below the list is below_cost',
        () async {
          h.signIn(admin);
          final draft = await draftWith();
          final item = draft.items.single.id;
          final edited = _ok(
            await h.sale.editPrices(
              draft.id,
              EditPricesRequest(
                currency: MoneyCurrency.syp,
                items: [
                  EditedPriceRequest(id: item, adjustedUnitPrice: _syp('5600')),
                ],
              ),
            ),
          );
          expect(edited.items.single.adjustedUnitPrice.syp, _syp('5600'));
          final error = _err(
            await h.sale.editPrices(
              draft.id,
              EditPricesRequest(
                currency: MoneyCurrency.usd,
                items: [
                  EditedPriceRequest(id: item, adjustedUnitPrice: _usd('1')),
                ],
              ),
            ),
          );
          expect(error.code, ApiCodes.belowCost);
        },
      );

      test('debt without a customer is customer_required', () async {
        final draft = await draftWith(customer: null);
        final error = _err(
          await h.sale.finalize(
            draft.id,
            const FinalizeRequest(
              paymentMode: PaymentMode.debt,
              paymentCurrency: MoneyCurrency.usd,
            ),
          ),
        );
        expect(error.type, ApiErrorType.validation);
        expect(error.code, ApiCodes.customerRequired);
      });

      test('finalize full: paid; debt: unpaid, all due', () async {
        final full = await finalInvoice();
        expect(full.status, InvoiceStatus.finalized);
        expect(full.payment.status, PaymentStatus.paid);
        expect(full.payment.due.syp.isZero, isTrue);
        expect(full.returns.isWindowOpen, isTrue);
        final debt = await finalInvoice(mode: PaymentMode.debt);
        expect(debt.payment.status, PaymentStatus.unpaid);
        expect(debt.payment.paid.syp.isZero, isTrue);
        expect(debt.payment.due.syp, _syp('11980'));
      });

      test('a final invoice is not a draft any more', () async {
        final invoice = await finalInvoice();
        final error = _err(
          await h.sale.addItem(
            invoice.id,
            const AddItemRequest.product(_p1, quantity: 1),
          ),
        );
        expect(error.type, ApiErrorType.notFound);
        expect(error.code, ApiCodes.draftNotFound);
      });

      test('cancel: the seller cancels their own draft, once', () async {
        final draft = await draftWith();
        final cancelled = _ok(await h.sale.cancel(draft.id));
        expect(cancelled.status, InvoiceStatus.cancelled);
        expect(cancelled.expiresAt, isNull);
        expect(
          _err(await h.sale.cancel(draft.id)).code,
          ApiCodes.draftNotFound,
        );
      });

      test("cancel: another seller's draft is 403, an admin may", () async {
        h.signIn(admin);
        final draft = await draftWith();
        h.signIn(worker);
        expect(_err(await h.sale.cancel(draft.id)).code, ApiCodes.forbidden);
        final own = await draftWith();
        h.signIn(admin);
        expect(
          _ok(await h.sale.cancel(own.id)).status,
          InvoiceStatus.cancelled,
        );
      });

      test('a draft expires 120 minutes after it was opened', () async {
        final draft = await draftWith();
        expect(draft.expiresAt, DateTime.utc(2026, 12, 13, 11));
        h.wait(const Duration(minutes: 119));
        expect(
          _ok(await h.sale.changeQuantity(draft.id, draft.items.single.id, 3))
              .items
              .single
              .quantity,
          3,
        );
        h.wait(const Duration(minutes: 1));
        expect(
          _err(await h.sale.removeItem(draft.id, draft.items.single.id)).code,
          ApiCodes.draftNotFound,
        );
        // Reading it and cancelling it too.
        expect(_err(await h.sale.draft(draft.id)).code, ApiCodes.draftNotFound);
        expect(
          _err(await h.sale.cancel(draft.id, reason: 'تأخر')).code,
          ApiCodes.draftNotFound,
        );
      });

      test('finalizing a draft without items is invoice_empty', () async {
        final draft = _ok(await h.sale.open(const OpenDraftRequest()));
        final error = _err(
          await h.sale.finalize(
            draft.id,
            const FinalizeRequest(
              paymentMode: PaymentMode.full,
              paymentCurrency: MoneyCurrency.usd,
            ),
          ),
        );
        expect(error.code, ApiCodes.invoiceEmpty);
      });

      group('the unfinished sale of a seller', () {
        Future<InvoiceModel?> mine() async {
          final found = await h.sale.openDraft(worker.id.value);
          return _ok<InvoiceModel?>(found);
        }

        test('none', () async {
          expect(await mine(), isNull);
        });

        test('with its lines, until it expires', () async {
          final draft = await draftWith();
          final found = await mine();
          expect(found?.id, draft.id);
          expect(found?.items, hasLength(1));
          h.wait(const Duration(minutes: 120));
          expect(await mine(), isNull);
        });

        test('not once cancelled or final', () async {
          final draft = await draftWith();
          _ok(await h.sale.cancel(draft.id));
          await finalInvoice();
          expect(await mine(), isNull);
        });

        test('one with products before a newer empty one', () async {
          final draft = await draftWith();
          h.wait(const Duration(minutes: 1));
          _ok(await h.sale.open(const OpenDraftRequest()));
          expect((await mine())?.id, draft.id);
        });

        test("an admin gets their own, not a worker's", () async {
          await draftWith();
          h.signIn(admin);
          expect(_ok(await h.sale.openDraft(admin.id.value)), isNull);
        });

        test('offline', () async {
          h.setOffline(offline: true);
          expect(
            _err(await h.sale.openDraft(worker.id.value)).type,
            ApiErrorType.network,
          );
        });
      });

      test('the kept draft id reads the draft back', () async {
        final draft = await draftWith();
        expect(_ok(await h.sale.draft(draft.id)).items, hasLength(1));
      });
    });

    group('reading invoices', () {
      test('a worker lists only their own, newest first', () async {
        const query = InvoicesQueryRequest();
        final before = _ok(await h.reader.invoices(query)).pagination.total;
        final first = await finalInvoice();
        h.wait(const Duration(minutes: 1));
        final second = await finalInvoice();
        final page = _ok(await h.reader.invoices(query));
        expect(page.items.take(2).map((i) => i.id), [second.id, first.id]);
        expect(page.items.first.items, isEmpty, reason: 'list rows');
        expect(page.pagination.total, before + 2);
        expect(page.items.map((i) => i.seller?.id).toSet(), {worker.id.value});
      });

      test('an admin lists everyone, and filters', () async {
        await finalInvoice();
        h.signIn(admin);
        final all = _ok(await h.reader.invoices(const InvoicesQueryRequest()));
        expect(all.items.length, greaterThan(1));
        final byName = _ok(
          await h.reader.invoices(
            const InvoicesQueryRequest(customerName: 'ليلى'),
          ),
        );
        expect(byName.items.every((i) => i.customer?.id == _doctor), isTrue);
        final drafts = _ok(
          await h.reader.invoices(
            const InvoicesQueryRequest(status: InvoiceStatus.draft),
          ),
        );
        expect(drafts.items, isEmpty);
      });

      test('an open draft and a cancelled one are not invoices', () async {
        const query = InvoicesQueryRequest();
        final before = _ok(await h.reader.invoices(query));
        await draftWith();
        final cancelled = await draftWith();
        _ok(await h.sale.cancel(cancelled.id));
        final after = _ok(await h.reader.invoices(query));
        expect(after.items.map((i) => i.id), before.items.map((i) => i.id));
        expect(after.pagination.total, before.pagination.total);
        final onlyCancelled = _ok(
          await h.reader.invoices(
            const InvoicesQueryRequest(status: InvoiceStatus.cancelled),
          ),
        );
        expect(
          onlyCancelled.items.map((i) => i.id),
          isNot(contains(cancelled.id)),
        );
      });

      test('a number comes with finalize, without gaps (v17)', () async {
        final last = await finalInvoice();
        final cancelled = await draftWith();
        expect(cancelled.invoiceNumber, 'DRAFT-${cancelled.id}');
        _ok(await h.sale.cancel(cancelled.id));
        final next = await finalInvoice();
        int count(InvoiceModel i) => int.parse(i.invoiceNumber.split('-').last);
        expect(next.invoiceNumber, startsWith('INV-'));
        expect(count(next), count(last) + 1);
      });

      test('a draft is not found by its number (v17)', () async {
        final draft = await draftWith();
        expect(
          _err(await h.reader.byNumber(draft.invoiceNumber)).code,
          ApiCodes.notFound,
        );
      });

      test('everyone lists only their own drafts (v17)', () async {
        await draftWith();
        h.signIn(admin);
        final drafts = _ok(
          await h.reader.invoices(
            InvoicesQueryRequest(
              status: InvoiceStatus.draft,
              sellerId: worker.id.value,
            ),
          ),
        );
        expect(drafts.items, isEmpty);
      });

      test("another worker's invoice is 403", () async {
        h.signIn(admin);
        final others = _ok(
          await h.reader.invoices(const InvoicesQueryRequest()),
        ).items;
        final theirs = others.firstWhere(
          (i) => i.seller?.id == FakeSalesRepo.otherSellerId,
        );
        h.signIn(worker);
        expect(
          _err(await h.reader.invoice(theirs.id)).code,
          ApiCodes.forbidden,
        );
        expect(
          _err(await h.reader.byNumber(theirs.invoiceNumber)).code,
          ApiCodes.forbidden,
        );
      });

      test('by number: found, or 404 not_found', () async {
        final invoice = await finalInvoice();
        final found = _ok(await h.reader.byNumber(invoice.invoiceNumber));
        expect(found.id, invoice.id);
        expect(found.items, isNotEmpty);
        final error = _err(await h.reader.byNumber('INV-000000-99999'));
        expect(error.type, ApiErrorType.notFound);
        expect(error.code, ApiCodes.notFound);
      });
    });

    group('returns', () {
      test('a worker tapping an item gets 403 forbidden', () async {
        final invoice = await finalInvoice();
        final error = _err(
          await h.returns.returnItem(invoice.id, invoice.items.single.id),
        );
        expect(error.code, ApiCodes.forbidden);
      });

      test('tap, reissue, and the settlement reduces the debt first', () async {
        final invoice = await finalInvoice(mode: PaymentMode.debt);
        h.signIn(admin);
        final item = invoice.items.single.id;
        final tap = _ok(
          await h.returns.returnItem(invoice.id, item, quantity: 1),
        );
        expect(tap.returned.deferred, isTrue);
        expect(tap.returned.total.syp, _syp('5990'));
        expect(tap.invoice.items.single.returnableQuantity, 1);
        expect(
          _err(await h.returns.returnItem(invoice.id, item, quantity: 2)).code,
          ApiCodes.returnQuantityExceeded,
          reason: 'only 1 left',
        );

        final fresh = _ok(
          await h.returns.reissue(
            invoice.id,
            const ReissueRequest(settlement: ReturnSettlement.storeCredit),
          ),
        );
        expect(fresh.reissue.reason, ReissueReason.returned);
        expect(fresh.reissue.replaces?.id, invoice.id);
        expect(fresh.items.single.quantity, 1);
        expect(fresh.payment.due.syp, _syp('5990'));

        final old = _ok(await h.reader.invoice(invoice.id));
        expect(old.status, InvoiceStatus.replaced);
        expect(old.reissue.replacedBy?.id, fresh.id);

        final settled = _ok(await h.returns.returnsOf(invoice.id)).single;
        expect(settled.deferred, isFalse);
        expect(settled.reissuedInvoiceId, fresh.id);
        expect(settled.settlement.debtReduced.syp, _syp('5990'));
        expect(settled.settlement.storeCredit.syp.isZero, isTrue);

        final again = _err(
          await h.returns.reissue(
            invoice.id,
            const ReissueRequest(settlement: ReturnSettlement.storeCredit),
          ),
        );
        expect(again.code, ApiCodes.invoiceReplaced);
        expect(again.fieldErrors.keys, contains('invoice'));
      });

      test('a paid invoice refunds in the chosen currency', () async {
        final invoice = await finalInvoice();
        h.signIn(admin);
        await h.returns.returnItem(
          invoice.id,
          invoice.items.single.id,
          quantity: 1,
        );
        _ok(
          await h.returns.reissue(
            invoice.id,
            const ReissueRequest(
              settlement: ReturnSettlement.refund,
              refundCurrency: MoneyCurrency.usd,
              refundMethod: PaymentMethod.cash,
            ),
          ),
        );
        final refund = _ok(await h.returns.returnsOf(invoice.id))
            .single
            .settlement
            .refund;
        expect(refund.currency, MoneyCurrency.usd);
        expect(refund.amount, _usd('45'));
        expect(refund.method, PaymentMethod.cash);
      });

      test('after the window it is return_window_closed', () async {
        final invoice = await finalInvoice();
        h
          ..signIn(admin)
          ..wait(const Duration(days: 32));
        final error = _err(
          await h.returns.returnItem(invoice.id, invoice.items.single.id),
        );
        expect(error.code, ApiCodes.returnWindowClosed);
      });
    });

    group('debts', () {
      test('pay part of an invoice: the server value and allocation', () async {
        final invoice = await finalInvoice(mode: PaymentMode.debt);
        h.signIn(admin);
        final payment = _ok(
          await h.debts.pay(
            invoice.id,
            PayInvoiceRequest(amount: _usd('10'), currency: MoneyCurrency.usd),
          ),
        );
        expect(payment.amount, _usd('10'));
        expect(payment.value.syp, _syp('1330'));
        expect(payment.allocations.single.invoiceId, invoice.id);
        final after = _ok(await h.reader.invoice(invoice.id));
        expect(after.invoiceNumber, invoice.invoiceNumber);
        expect(after.payment.status, PaymentStatus.partial);
        expect(after.payments, hasLength(1));
      });

      test('more than due is amount_exceeds_due on amount', () async {
        final invoice = await finalInvoice(mode: PaymentMode.debt);
        h.signIn(admin);
        final error = _err(
          await h.debts.pay(
            invoice.id,
            PayInvoiceRequest(
              amount: _usd('1000'),
              currency: MoneyCurrency.usd,
            ),
          ),
        );
        expect(error.code, ApiCodes.amountExceedsDue);
        expect(error.fieldErrors.keys, contains('amount'));
      });

      test('a worker paying their own invoice gets 403 forbidden', () async {
        final invoice = await finalInvoice(mode: PaymentMode.debt);
        final error = _err(
          await h.debts.pay(
            invoice.id,
            PayInvoiceRequest(amount: _usd('10'), currency: MoneyCurrency.usd),
          ),
        );
        expect(error.code, ApiCodes.forbidden);
      });
    });

    group('payment status', () {
      test('"مدفوعة" records one payment for all that is due, in the '
          'currency and method sent', () async {
        final invoice = await finalInvoice(mode: PaymentMode.debt);
        h.signIn(admin);
        final after = _ok(
          await h.debts.changePaymentStatus(
            invoice.id,
            const PaymentStatusRequest.paid(
              currency: MoneyCurrency.usd,
              method: PaymentMethod.card,
              note: 'دفع عند التسليم',
            ),
          ),
        );
        expect(after.id, invoice.id);
        expect(after.invoiceNumber, invoice.invoiceNumber);
        expect(after.payment.status, PaymentStatus.paid);
        expect(after.payment.due.usd.isZero, isTrue);
        expect(after.payment.paid, invoice.payment.due);
        final entry = after.payments.single;
        expect(entry.currency, MoneyCurrency.usd);
        expect(entry.method, PaymentMethod.card);
        expect(entry.isVoided, isFalse);
      });

      test('"دين" voids the payments: all of it is owed again', () async {
        final invoice = await finalInvoice();
        expect(invoice.payment.status, PaymentStatus.paid);
        h.signIn(admin);
        final after = _ok(
          await h.debts.changePaymentStatus(
            invoice.id,
            const PaymentStatusRequest.unpaid(reason: 'شيك مرتجع'),
          ),
        );
        expect(after.payment.status, PaymentStatus.unpaid);
        expect(after.payment.paid.usd.isZero, isTrue);
        expect(after.payment.due, invoice.totals.adjusted);
        expect(after.payments.single.isVoided, isTrue);
      });

      test('"دين" on a walk-in invoice is customer_required (target: '
          'backend follow-up)', () async {
        final invoice = await finalInvoice(customer: null);
        expect(invoice.customer, isNull);
        h.signIn(admin);
        final error = _err(
          await h.debts.changePaymentStatus(
            invoice.id,
            const PaymentStatusRequest.unpaid(),
          ),
        );
        expect(error.statusCode, 422);
        expect(error.code, ApiCodes.customerRequired);
      });

      test('already paid is already_paid with the message', () async {
        final invoice = await finalInvoice();
        h.signIn(admin);
        final error = _err(
          await h.debts.changePaymentStatus(
            invoice.id,
            const PaymentStatusRequest.paid(currency: MoneyCurrency.syp),
          ),
        );
        expect(error.code, ApiCodes.alreadyPaid);
        expect(error.message, 'الفاتورة مدفوعة بالكامل أصلاً.');
      });

      test('a worker gets 403 forbidden', () async {
        final invoice = await finalInvoice(mode: PaymentMode.debt);
        final error = _err(
          await h.debts.changePaymentStatus(
            invoice.id,
            const PaymentStatusRequest.paid(currency: MoneyCurrency.syp),
          ),
        );
        expect(error.code, ApiCodes.forbidden);
      });

      test('a draft is validation_failed', () async {
        final draft = await draftWith();
        h.signIn(admin);
        final error = _err(
          await h.debts.changePaymentStatus(
            draft.id,
            const PaymentStatusRequest.unpaid(),
          ),
        );
        expect(error.code, ApiCodes.validationFailed);
      });
    });

    group('account', () {
      test('the account: 403 for a worker, balances for an admin', () async {
        await finalInvoice(mode: PaymentMode.debt);
        expect(_err(await h.debts.account(_doctor)).code, ApiCodes.forbidden);
        h.signIn(admin);
        final account = _ok(await h.debts.account(_doctor));
        expect(account.customer.id, _doctor);
        expect(account.outstandingDebt.syp.isZero, isFalse);
        expect(account.openInvoices, isNotEmpty);
        expect(account.openInvoicesCount, account.openInvoices.length);
      });
    });

    test('offline is a network error', () async {
      h.setOffline(offline: true);
      expect(
        _err(await h.reader.invoices(const InvoicesQueryRequest())).type,
        ApiErrorType.network,
      );
      expect(
        _err(await h.sale.open(const OpenDraftRequest())).type,
        ApiErrorType.network,
      );
    });

    test('product 1 prices are the fake catalog ones', () {
      expect(
        fakeCatalog.firstWhere((p) => p.id == _p1).prices.first.usd,
        _usd('45'),
      );
    });
  });
}

/// v14: each line has its own price (docs/api_contract.md "Line prices").
void runLinePricesContract(String name, SalesHarness Function() create) {
  group('$name contract, a price per line', () {
    late SalesHarness h;
    late InvoiceModel draft;

    setUp(() async {
      h = create();
      draft = _ok(
        await h.sale.open(const OpenDraftRequest(priceTier: PriceTier.first)),
      );
      for (final id in [_p1, 2]) {
        draft = _ok<InvoiceModel>(
          await h.sale.addItem(
            draft.id,
            AddItemRequest.product(id, quantity: 1),
          ),
        );
      }
    });

    test('every line carries its own tier, starting on first', () {
      expect(draft.items.map((i) => i.priceTier).toSet(), {PriceTier.first});
      expect(draft.items.first.categoryKey, 'dental');
    });

    test('switching a line re-prices only that line', () async {
      final [a, b] = draft.items;
      final switched = _ok(
        await h.sale.changeLineTier(draft.id, a.id, PriceTier.second),
      );
      expect(switched.items.first.priceTier, PriceTier.second);
      expect(switched.items.first.adjustedUnitPrice.usd, _usd('40'));
      expect(switched.items.last.priceTier, PriceTier.first);
      expect(switched.items.last.adjustedUnitPrice, b.adjustedUnitPrice);
      final back = _ok(
        await h.sale.changeLineTier(draft.id, a.id, PriceTier.first),
      );
      expect(back.items.first.adjustedUnitPrice.usd, _usd('45'));
    });

    test('switching an unknown line is not_found', () async {
      final error = _err(
        await h.sale.changeLineTier(draft.id, 999999, PriceTier.second),
      );
      expect(error.type, ApiErrorType.notFound);
    });

    test('a new customer never re-prices a line', () async {
      _ok(
        await h.sale.changeLineTier(
          draft.id,
          draft.items.first.id,
          PriceTier.second,
        ),
      );
      final changed = _ok(
        await h.sale.update(
          draft.id,
          UpdateDraftRequest(customerId: _student.value),
        ),
      );
      expect(changed.items.map((i) => i.priceTier), [
        PriceTier.second,
        PriceTier.first,
      ]);
    });
  });
}
