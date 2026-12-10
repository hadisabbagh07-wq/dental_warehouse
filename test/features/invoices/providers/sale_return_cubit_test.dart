import 'dart:math';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:flutter_test/flutter_test.dart';

FakeInvoicesRepo _server([Set<Permission>? permissions]) {
  final perms = permissions ?? defaultPermissionsFor(Role.worker);
  return FakeInvoicesRepo(
    permissions: () async => perms,
    catalog: FakeProductsRepo(
      permissions: () async => perms,
      latency: Duration.zero,
    ),
    latency: Duration.zero,
    clock: () => DateTime.utc(2026, 12, 9, 10),
  );
}

/// Each screen draws its own key; [seed] keeps tests repeatable.
SaleReturnCubit _cubit(FakeInvoicesRepo s, int id, {int seed = 1}) =>
    SaleReturnCubit(s, s, SaleInvoiceId(id), random: Random(seed));

/// The first (only) line id of an invoice in [s].
int _line(SaleReturnState s) =>
    (s as SaleReturnReady).details.lines.first.lineId;

TypeMatcher<SaleReturnReady> _breakdown({
  required Money debt,
  required Money cash,
}) => isA<SaleReturnReady>().having(
  (s) => (s.settled?.debtReduction, s.settled?.cashRefund),
  'debt, cash',
  (debt, cash),
);

void main() {
  late FakeInvoicesRepo server;
  setUp(() => server = _server());

  blocTest<SaleReturnCubit, SaleReturnState>(
    'load: the invoice, nothing picked yet, one key',
    build: () => _cubit(server, 497),
    act: (c) => c.load(),
    expect: () => [
      const SaleReturnState.loading(),
      isA<SaleReturnReady>()
          .having((s) => s.quantities, 'quantities', isEmpty)
          .having((s) => s.settled, 'settled', isNull)
          .having((s) => s.idempotencyKey, 'key', hasLength(36)),
    ],
  );

  blocTest<SaleReturnCubit, SaleReturnState>(
    'partial sale: debt first (270,000), then cash (315,000)',
    build: () => _cubit(server, 497),
    act: (c) async {
      await c.load();
      c.setQuantity(_line(c.state), 1);
    },
    skip: 2,
    expect: () => [
      _breakdown(debt: const Money.syp(270000), cash: const Money.syp(315000)),
    ],
  );

  blocTest<SaleReturnCubit, SaleReturnState>(
    'cash sale: all refunded; credit sale: all off the debt',
    build: () => _cubit(server, 498),
    act: (c) async {
      await c.load();
      c.setQuantity(_line(c.state), 2);
    },
    skip: 2,
    expect: () => [
      _breakdown(debt: const Money.syp(0), cash: const Money.syp(312000)),
    ],
  );

  test('credit sale in USD: the whole value comes off the debt', () async {
    final c = _cubit(server, 499);
    await c.load();
    c.setQuantity(_line(c.state), 1);
    final s = c.state as SaleReturnReady;
    expect(s.settled!.cashRefund, const Money.usdCents(0));
    expect(s.settled!.debtReduction, s.details.invoice.total);
    expect(s.settled!.amount.currency, Currency.usd);
    await c.close();
  });

  blocTest<SaleReturnCubit, SaleReturnState>(
    'quantities are capped at what is still returnable; 0 unpicks',
    build: () => _cubit(server, 498),
    act: (c) async {
      await c.load();
      final line = _line(c.state);
      c
        ..setQuantity(line, 9)
        ..setQuantity(line, 0)
        ..setQuantity(12345, 1);
    },
    skip: 2,
    expect: () => [
      isA<SaleReturnReady>().having((s) => s.quantities.values, 'q', [3]),
      isA<SaleReturnReady>()
          .having((s) => s.quantities, 'q', isEmpty)
          .having((s) => s.settled, 'settled', isNull),
    ],
  );

  blocTest<SaleReturnCubit, SaleReturnState>(
    'confirm with nothing picked does nothing',
    build: () => _cubit(server, 497),
    act: (c) async {
      await c.load();
      await c.confirm();
    },
    skip: 2,
    expect: () => const <SaleReturnState>[],
  );

  test('confirm saves once and ends with the updated invoice', () async {
    final c = _cubit(server, 497);
    await c.load();
    c.setQuantity(_line(c.state), 1);
    await Future.wait([c.confirm(), c.confirm()]);
    final done = c.state as SaleReturnDone;
    expect(done.saved.number, 'R-000031');
    expect(done.saved.cashRefund, const Money.syp(315000));
    expect(done.details.returns, hasLength(1));
    expect(done.details.remainingDebt, const Money.syp(0));
    expect(
      server.debtOf(const CustomerId(3), Currency.syp),
      const Money.syp(400000 - 270000),
    );
    await c.close();
  });

  test('two returns: the second is all cash, then nothing is left', () async {
    final first = _cubit(server, 497);
    await first.load();
    first.setQuantity(_line(first.state), 1);
    await first.confirm();
    await first.close();

    final second = _cubit(server, 497, seed: 2);
    await second.load();
    second.setQuantity(_line(second.state), 5);
    final s = second.state as SaleReturnReady;
    expect(s.quantities.values, [1], reason: 'capped at what is left');
    expect(s.settled!.debtReduction, const Money.syp(0));
    expect(s.settled!.cashRefund, const Money.syp(585000));
    await second.confirm();
    expect(
      (second.state as SaleReturnDone).details.returnStatus,
      ReturnStatus.full,
    );
    await second.close();
  });

  test('over-return (someone returned meanwhile): reload and cap', () async {
    final c = _cubit(server, 498);
    await c.load();
    final line = _line(c.state);
    c.setQuantity(line, 3);
    // Another device returns 2 of the 3 left.
    await server.createReturn(const SaleInvoiceId(498), [
      (lineId: line, quantity: 2),
    ], idempotencyKey: 'other');
    await c.confirm();
    final s = c.state as SaleReturnReady;
    expect(s.error?.code, ReturnErrorCodes.invalidReturn);
    expect(s.quantities.values, [1]);
    expect(s.details.lines.single.returnedQuantity, 3);
    expect(s.saving, isFalse);
    await c.close();
  });

  test('offline confirm keeps the picks and the key', () async {
    final c = _cubit(server, 497);
    await c.load();
    c.setQuantity(_line(c.state), 1);
    final key = (c.state as SaleReturnReady).idempotencyKey;
    server.offline = true;
    await c.confirm();
    final s = c.state as SaleReturnReady;
    expect(s.error?.type, ApiErrorType.network);
    expect(s.quantities.values, [1]);
    expect(s.idempotencyKey, key);
    server.offline = false;
    await c.confirm();
    expect(c.state, isA<SaleReturnDone>());
    await c.close();
  });

  blocTest<SaleReturnCubit, SaleReturnState>(
    'a missing invoice is a load failure',
    build: () => _cubit(server, 9),
    act: (c) => c.load(),
    expect: () => [
      const SaleReturnState.loading(),
      isA<SaleReturnLoadFailure>().having(
        (s) => s.error.type,
        'type',
        ApiErrorType.notFound,
      ),
    ],
  );

  test('without createReturn the server refuses (403)', () async {
    final s = _server(const {Permission.createSalesInvoice});
    final c = _cubit(s, 497);
    await c.load();
    c.setQuantity(_line(c.state), 1);
    await c.confirm();
    expect((c.state as SaleReturnReady).error?.type, ApiErrorType.permission);
    await c.close();
  });
}
