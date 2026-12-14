import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_state.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repo/sales_contract_test.dart' show admin, worker;

void main() {
  late FakeSalesRepo server;

  setUp(
    () => server = FakeSalesRepo(user: () => worker, latency: Duration.zero),
  );

  InvoiceDetailsCubit cubit(int id) {
    final c = InvoiceDetailsCubit(server, server, id);
    addTearDown(c.close);
    return c;
  }

  test('loads the invoice with its lines and the replacement link', () async {
    final c = cubit(494);
    final states = <InvoiceDetailsState>[];
    final sub = c.stream.listen(states.add);
    await c.load();
    await sub.cancel();
    expect(states.first, const InvoiceDetailsState.loading());
    final invoice = (c.state as InvoiceDetailsSuccess).invoice;
    expect(invoice.invoiceNumber, 'INV-202612-00494');
    expect(invoice.items, isNotEmpty);
    expect(invoice.reissue.replacedBy?.id, 495);
  });

  test("another seller's invoice is a 403; unknown is 404", () async {
    final other = cubit(497);
    await other.load();
    expect(
      (other.state as InvoiceDetailsFailure).error.type,
      ApiErrorType.permission,
    );
    final unknown = cubit(9999);
    await unknown.load();
    expect(
      (unknown.state as InvoiceDetailsFailure).error.type,
      ApiErrorType.notFound,
    );
  });

  test('a failed refresh keeps the invoice on screen', () async {
    final c = cubit(502);
    await c.load();
    server.offline = true;
    await c.refresh();
    final s = c.state as InvoiceDetailsSuccess;
    expect(s.invoice.id, 502);
    expect(s.staleError?.type, ApiErrorType.network);
    server.offline = false;
    await c.refresh();
    expect((c.state as InvoiceDetailsSuccess).staleError, isNull);
  });

  test('offline, then retry', () async {
    server.offline = true;
    final c = cubit(502);
    await c.load();
    expect((c.state as InvoiceDetailsFailure).error.type, ApiErrorType.network);
    server.offline = false;
    await c.load();
    expect((c.state as InvoiceDetailsSuccess).invoice.id, 502);
  });

  test('refresh before a success loads with the skeleton', () async {
    server.offline = true;
    final c = cubit(502);
    await c.load();
    server.offline = false;
    final states = <InvoiceDetailsState>[];
    final sub = c.stream.listen(states.add);
    await c.refresh();
    await sub.cancel();
    expect(states.first, const InvoiceDetailsState.loading());
    expect(c.state, isA<InvoiceDetailsSuccess>());
  });

  test('a reissue shows its settled return on both invoices', () async {
    final old = cubit(494);
    await old.load();
    final settled = (old.state as InvoiceDetailsSuccess).returns.single;
    expect(settled.items.single.quantity, 1);
    expect(settled.settlement.storeCredit.usd.isZero, isFalse);
    final fresh = cubit(495);
    await fresh.load();
    expect(
      (fresh.state as InvoiceDetailsSuccess).returns.single.id,
      settled.id,
    );
    final plain = cubit(502);
    await plain.load();
    expect((plain.state as InvoiceDetailsSuccess).returns, isEmpty);
  });

  test('returned but not reissued: the pending return shows', () async {
    final asAdmin = FakeSalesRepo(user: () => admin, latency: Duration.zero);
    final item = (await asAdmin.invoice(498)).dataOrNull!.items.single;
    await asAdmin.returnItem(498, item.id, quantity: 2);
    final c = InvoiceDetailsCubit(asAdmin, asAdmin, 498);
    addTearDown(c.close);
    await c.load();
    final s = c.state as InvoiceDetailsSuccess;
    expect(s.pending?.items.single.quantity, 2);
    expect(s.returns, isEmpty);
  });
}
