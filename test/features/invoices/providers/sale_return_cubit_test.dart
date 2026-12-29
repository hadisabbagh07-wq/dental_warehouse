import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_state.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/unit_products.dart';
import '../repo/sales_contract_test.dart' show admin, worker;

/// The fake server, recording what the return screen sends.
final class _Spy implements ReturnsRepo {
  new(this.inner);

  final FakeSalesRepo inner;
  final taps = <({int item, int? quantity})>[];
  final reissues = <ReissueRequest>[];

  @override
  Future<ApiResult<ReturnTapModel>> returnItem(
    int invoiceId,
    int itemId, {
    int? quantity,
  }) {
    taps.add((item: itemId, quantity: quantity));
    return inner.returnItem(invoiceId, itemId, quantity: quantity);
  }

  @override
  Future<ApiResult<InvoiceModel>> reissue(
    int invoiceId,
    ReissueRequest request,
  ) {
    reissues.add(request);
    return inner.reissue(invoiceId, request);
  }

  @override
  Future<ApiResult<List<ReturnModel>>> returnsOf(int invoiceId) =>
      inner.returnsOf(invoiceId);
}

void main() {
  late FakeSalesRepo server;
  late _Spy spy;
  var asAdmin = true;

  setUp(() {
    asAdmin = true;
    server = FakeSalesRepo(
      user: () => asAdmin ? admin : worker,
      latency: Duration.zero,
    );
    spy = _Spy(server);
  });

  SaleReturnCubit cubit(int id) {
    final c = SaleReturnCubit(
      server,
      spy,
      id,
      refundCurrency: MoneyCurrency.usd,
    );
    addTearDown(c.close);
    return c;
  }

  SaleReturnReady ready(SaleReturnCubit c) => c.state as SaleReturnReady;

  test('load: the invoice, nothing pending, store credit by default', () async {
    final c = cubit(498);
    final states = <SaleReturnState>[];
    final sub = c.stream.listen(states.add);
    await c.load();
    await sub.cancel();
    expect(states.first, const SaleReturnState.loading());
    final s = ready(c);
    expect(s.invoice.id, 498);
    expect(s.pending, isNull);
    expect(s.settlement, ReturnSettlement.storeCredit);
    expect(s.refundCurrency, MoneyCurrency.usd);
    expect(s.canReissue, isFalse);
  });

  test('a walk-in sale can only be refunded', () async {
    final c = cubit(502);
    await c.load();
    expect(ready(c).settlement, ReturnSettlement.refund);
    c.setSettlement(ReturnSettlement.storeCredit);
    expect(ready(c).settlement, ReturnSettlement.refund);
  });

  test('a scanned product: its line first; nothing is returned', () async {
    final draft = await server.open(const OpenDraftRequest());
    final id = draft.dataOrNull!.id;
    for (final product in [1, 3]) {
      await server.addItem(id, AddItemRequest.product(product, quantity: 1));
    }
    await server.finalize(
      id,
      const FinalizeRequest(
        paymentMode: PaymentMode.full,
        paymentCurrency: MoneyCurrency.usd,
      ),
    );
    final c = cubit(id);
    await c.load();
    final items = ready(c).invoice.items;
    expect(ready(c).lines, items);
    expect(ready(c).scannedLine, isNull);
    final last = items.last;
    c.scanned(last.productId, last.productName);
    expect(ready(c).lines.first, last);
    expect(ready(c).lines, hasLength(items.length));
    expect(ready(c).scannedLine, last);
    c.scanned(9999, 'منتج آخر');
    expect(ready(c).scannedLine, isNull);
    expect(ready(c).lines, items);
    expect(spy.taps, isEmpty);
  });

  test('a scanned box finds the line of boxes, else the product', () async {
    final sales = FakeSalesRepo(
      user: () => admin,
      catalog: [unitProduct],
      latency: Duration.zero,
    );
    final id = (await sales.open(const OpenDraftRequest())).dataOrNull!.id;
    for (final unit in [1, 2]) {
      await sales.addItem(
        id,
        AddItemRequest.product(1, quantity: 1, productUnitId: unit),
      );
    }
    await sales.finalize(
      id,
      const FinalizeRequest(
        paymentMode: PaymentMode.full,
        paymentCurrency: MoneyCurrency.usd,
      ),
    );
    final c = SaleReturnCubit(sales, sales, id);
    addTearDown(c.close);
    await c.load();
    c.scanned(1, unitProduct.name, unitId: 2);
    expect(ready(c).scannedLine?.unitName, 'علبة');
    expect(ready(c).lines.map((l) => l.unitName), ['علبة', 'قطعة']);
    c.scanned(1, unitProduct.name, unitId: 3);
    expect(ready(c).scannedLine?.unitName, 'قطعة');
  });

  test('the quantity starts at 1 and is always sent', () async {
    final c = cubit(498);
    await c.load();
    final item = ready(c).invoice.items.single;
    expect(ready(c).quantityOf(item), 1);
    await c.returnItem(item.id);
    expect(spy.taps.single, (item: item.id, quantity: 1));
    final s = ready(c);
    expect(s.pending!.items.single.quantity, 1);
    expect(s.invoice.items.single.returnableQuantity, 3);
    expect(s.canReissue, isTrue);
  });

  test('a chosen quantity is sent as is', () async {
    final c = cubit(498);
    await c.load();
    final item = ready(c).invoice.items.single;
    c.setQuantity(item.id, 3);
    expect(ready(c).quantityOf(item), 3);
    await c.returnItem(item.id);
    expect(spy.taps.single.quantity, 3);
    expect(ready(c).pending!.items.single.quantity, 3);
    expect(ready(c).invoice.items.single.returnableQuantity, 1);
    // The stepper goes back to 1.
    expect(ready(c).quantityOf(ready(c).invoice.items.single), 1);
  });

  test('a worker tapping an item gets 403, nothing changes', () async {
    asAdmin = false;
    final c = cubit(498);
    await c.load();
    final item = ready(c).invoice.items.single;
    await c.returnItem(item.id);
    final s = ready(c);
    expect(s.error?.type, ApiErrorType.permission);
    expect(s.failedAction, ReturnAction.returnItem);
    expect(s.pending, isNull);
    expect(s.invoice.items.single.returnableQuantity, 4);
  });

  test('offline: the error shows and nothing is retried', () async {
    final c = cubit(498);
    await c.load();
    final item = ready(c).invoice.items.single;
    server.offline = true;
    await c.returnItem(item.id);
    expect(ready(c).error?.type, ApiErrorType.network);
    expect(spy.taps, hasLength(1));
    expect(ready(c).busyItem, isNull);
  });

  test(
    'reissue with store credit: the new invoice; the old replaced',
    () async {
      final c = cubit(498);
      await c.load();
      await c.returnItem(ready(c).invoice.items.single.id);
      await c.reissue();
      final fresh = (c.state as SaleReturnDone).invoice;
      expect(fresh.id, 503);
      expect(fresh.reissue.replaces?.id, 498);
      expect(spy.reissues.single.toJson(), {'settlement': 'store_credit'});
      final old = (await server.invoice(498)).dataOrNull!;
      expect(old.status, InvoiceStatus.replaced);
      expect(old.reissue.replacedBy?.id, 503);
    },
  );

  test('reissue with a refund sends the currency and method', () async {
    final c = cubit(498);
    await c.load();
    final item = ready(c).invoice.items.single;
    // All 4 (2,340,000) is more than the debt (1,755,000).
    c.setQuantity(item.id, 4);
    await c.returnItem(item.id);
    expect(ready(c).coveredByDebt, isFalse);
    c
      ..setSettlement(ReturnSettlement.refund)
      ..setRefundCurrency(MoneyCurrency.syp)
      ..setRefundMethod(PaymentMethod.bankTransfer);
    await c.reissue();
    expect(spy.reissues.single.toJson(), {
      'settlement': 'refund',
      'refund_currency': 'syp',
      'refund_method': 'bank_transfer',
    });
    final settled = (await server.returnsOf(498)).dataOrNull!.single;
    // A partly paid invoice: the debt goes first, the rest is refunded.
    expect(settled.settlement.debtReduced.usd.isZero, isFalse);
    expect(settled.settlement.refund.currency, MoneyCurrency.syp);
  });

  test('covered by the debt: no choice; store credit is sent', () async {
    final c = cubit(498);
    await c.load();
    await c.returnItem(ready(c).invoice.items.single.id);
    expect(ready(c).coveredByDebt, isTrue);
    c.setSettlement(ReturnSettlement.refund);
    await c.reissue();
    expect(spy.reissues.single.toJson(), {'settlement': 'store_credit'});
    final settled = (await server.returnsOf(498)).dataOrNull!.single;
    expect(settled.settlement.debtReduced, settled.total);
    expect(settled.settlement.storeCredit.usd.isZero, isTrue);
  });

  test('a failed reissue keeps the screen and says why', () async {
    final c = cubit(498);
    await c.load();
    await c.returnItem(ready(c).invoice.items.single.id);
    server.offline = true;
    await c.reissue();
    final s = ready(c);
    expect(s.reissuing, isFalse);
    expect(s.failedAction, ReturnAction.reissue);
    expect(s.pending, isNotNull);
    expect(spy.reissues, hasLength(1));
  });

  test('a return tapped earlier is picked up on load', () async {
    final first = cubit(498);
    await first.load();
    final item = ready(first).invoice.items.single;
    first.setQuantity(item.id, 2);
    await first.returnItem(item.id);
    final again = cubit(498);
    await again.load();
    expect(ready(again).pending?.items.single.quantity, 2);
    expect(ready(again).canReissue, isTrue);
  });

  test("another seller's invoice fails to load with 403", () async {
    asAdmin = false;
    final c = cubit(497);
    await c.load();
    expect((c.state as SaleReturnFailure).error.type, ApiErrorType.permission);
  });
}
