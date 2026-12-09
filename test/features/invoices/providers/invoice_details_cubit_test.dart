import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_state.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/invoices_app.dart';

const _offline = ApiError(ApiErrorType.network);

ScriptedInvoiceReader _reader() {
  final perms = defaultPermissionsFor(Role.worker);
  return ScriptedInvoiceReader(
    FakeInvoicesRepo(
      permissions: () async => perms,
      catalog: FakeProductsRepo(
        permissions: () async => perms,
        latency: Duration.zero,
      ),
      latency: Duration.zero,
      clock: () => DateTime.utc(2026, 12, 9, 10),
    ),
  );
}

TypeMatcher<InvoiceDetailsSuccess> _invoice(String number) =>
    isA<InvoiceDetailsSuccess>()
        .having((s) => s.details.invoice.number, 'number', number)
        .having((s) => s.staleError, 'stale', isNull);

void main() {
  late ScriptedInvoiceReader reader;
  setUp(() => reader = _reader());

  blocTest<InvoiceDetailsCubit, InvoiceDetailsState>(
    'load: skeleton, then the invoice with its returns',
    build: () => InvoiceDetailsCubit(reader, const SaleInvoiceId(498)),
    act: (c) => c.load(),
    expect: () => [
      const InvoiceDetailsState.loading(),
      _invoice('S-000498')
          .having((s) => s.details.returns.single.number, 'return', 'R-000030'),
    ],
  );

  blocTest<InvoiceDetailsCubit, InvoiceDetailsState>(
    'a missing invoice is a notFound failure',
    build: () => InvoiceDetailsCubit(reader, const SaleInvoiceId(9)),
    act: (c) => c.load(),
    expect: () => [
      const InvoiceDetailsState.loading(),
      isA<InvoiceDetailsFailure>().having(
        (s) => s.error.type,
        'type',
        ApiErrorType.notFound,
      ),
    ],
  );

  blocTest<InvoiceDetailsCubit, InvoiceDetailsState>(
    'offline, then retry',
    build: () => InvoiceDetailsCubit(
      reader..failure = _offline,
      const SaleInvoiceId(500),
    ),
    act: (c) async {
      await c.load();
      reader.failure = null;
      await c.load();
    },
    expect: () => [
      const InvoiceDetailsState.loading(),
      const InvoiceDetailsState.failure(error: _offline),
      const InvoiceDetailsState.loading(),
      _invoice('S-000500'),
    ],
  );

  blocTest<InvoiceDetailsCubit, InvoiceDetailsState>(
    'refresh keeps the page: new data, or a stale error',
    build: () => InvoiceDetailsCubit(reader, const SaleInvoiceId(500)),
    act: (c) async {
      await c.load();
      await c.refresh();
      reader.failure = _offline;
      await c.refresh();
    },
    expect: () => [
      const InvoiceDetailsState.loading(),
      _invoice('S-000500'),
      isA<InvoiceDetailsSuccess>().having(
        (s) => s.staleError,
        'stale',
        _offline,
      ),
    ],
  );

  blocTest<InvoiceDetailsCubit, InvoiceDetailsState>(
    'refresh before a success loads with the skeleton',
    build: () => InvoiceDetailsCubit(reader, const SaleInvoiceId(500)),
    act: (c) => c.refresh(),
    expect: () => [const InvoiceDetailsState.loading(), _invoice('S-000500')],
  );
}
