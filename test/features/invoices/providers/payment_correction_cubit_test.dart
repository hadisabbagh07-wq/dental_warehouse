import 'dart:math';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/returns/payment_correction.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_audit/invoice_audit_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_correction/payment_correction_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:flutter_test/flutter_test.dart';

FakeInvoicesRepo _server(Set<Permission> perms) => FakeInvoicesRepo(
  permissions: () async => perms,
  catalog: FakeProductsRepo(
    permissions: () async => perms,
    latency: Duration.zero,
  ),
  latency: Duration.zero,
  clock: () => DateTime.utc(2026, 12, 9, 10),
  createdByName: () => 'مدير المستودع',
);

final Set<Permission> _admin = defaultPermissionsFor(Role.admin);
final Set<Permission> _worker = defaultPermissionsFor(Role.worker);

PaymentCorrectionCubit _cubit(FakeInvoicesRepo s, int id) =>
    PaymentCorrectionCubit(s, s, SaleInvoiceId(id), random: Random(1));

PaymentCorrectionReady _ready(PaymentCorrectionCubit c) =>
    c.state as PaymentCorrectionReady;

Set<CorrectionIssue> _issues(PaymentCorrectionCubit c) =>
    switch (_ready(c).result) {
      CorrectionRejected(:final issues) => issues,
      CorrectionAccepted() => const {},
    };

void main() {
  late FakeInvoicesRepo server;
  setUp(() => server = _server(_admin));

  blocTest<PaymentCorrectionCubit, PaymentCorrectionState>(
    'load starts on the current type and paid amount: unchanged',
    build: () => _cubit(server, 497),
    act: (c) => c.load(),
    expect: () => [
      const PaymentCorrectionState.loading(),
      isA<PaymentCorrectionReady>()
          .having((s) => s.type, 'type', PaymentType.partial)
          .having((s) => s.paid, 'paid', const Money.syp(900000))
          .having((s) => s.paidText, 'text', '900,000')
          .having((s) => s.showErrors, 'errors', isFalse)
          .having((s) => (s.result as CorrectionRejected).issues, 'issues', {
            CorrectionIssue.reasonRequired,
            CorrectionIssue.unchanged,
          }),
    ],
  );

  test('before/after follows the type and paid amount', () async {
    final c = _cubit(server, 497);
    await c.load();
    c.setType(PaymentType.credit);
    expect(
      _ready(c).after,
      const PaymentSettled(paid: Money.syp(0), debtAdded: Money.syp(1170000)),
    );
    c
      ..setType(PaymentType.partial)
      ..setPaidText('1,000,000');
    expect(
      _ready(c).after,
      const PaymentSettled(
        paid: Money.syp(1000000),
        debtAdded: Money.syp(170000),
      ),
    );
    c.setPaidText('1,170,000');
    expect(_ready(c).after, isA<PaymentRejected>());
    c.setPaidText('12.5');
    expect(_ready(c).paidError, isNotNull);
    await c.close();
  });

  test('reason required: validate shows it and refuses', () async {
    final c = _cubit(server, 497);
    await c.load();
    c.setType(PaymentType.cash);
    expect(_issues(c), {CorrectionIssue.reasonRequired});
    expect(c.validate(), isFalse);
    expect(_ready(c).showErrors, isTrue);
    c.setReason('  ');
    expect(c.validate(), isFalse);
    c.setReason('دفع الباقي نقداً');
    expect(_issues(c), isEmpty);
    expect(c.validate(), isTrue);
    await c.close();
  });

  test('save: the invoice as corrected, and the audit has it', () async {
    final c = _cubit(server, 497);
    await c.load();
    c
      ..setType(PaymentType.cash)
      ..setReason('دفع الباقي نقداً');
    await Future.wait([c.save(), c.save()]);
    final done = c.state as PaymentCorrectionDone;
    expect(done.details.invoice.paymentType, PaymentType.cash);
    expect(done.details.remainingDebt, const Money.syp(0));
    expect(done.details.corrected, isTrue);
    expect(
      server.debtOf(const CustomerId(3), Currency.syp),
      const Money.syp(400000 - 270000),
    );
    await c.close();

    final audit = InvoiceAuditCubit(server, const SaleInvoiceId(497));
    await audit.load();
    final entry = (audit.state as InvoiceAuditSuccess).entries.single;
    expect(entry.reason, 'دفع الباقي نقداً');
    expect(entry.byName, 'مدير المستودع');
    expect(entry.before.type, PaymentType.partial);
    expect(entry.after.type, PaymentType.cash);
    await audit.close();
  });

  test('an invoice with returns cannot be corrected', () async {
    final c = _cubit(server, 498);
    await c.load();
    c
      ..setType(PaymentType.credit)
      ..setReason('سبب');
    expect(_issues(c), contains(CorrectionIssue.hasReturns));
    expect(c.validate(), isFalse);
    await c.close();
  });

  test('no customer: credit is refused', () async {
    final c = _cubit(server, 496);
    await c.load();
    c
      ..setType(PaymentType.credit)
      ..setReason('سبب');
    expect((_ready(c).result as CorrectionRejected).payment, {
      PaymentIssue.customerRequired,
    });
    await c.close();
  });

  test('a Worker is refused by the server (403)', () async {
    final s = _server(_worker);
    final c = _cubit(s, 497);
    await c.load();
    c
      ..setType(PaymentType.cash)
      ..setReason('سبب');
    await c.save();
    expect(_ready(c).error?.statusCode, 403);
    expect(_ready(c).saving, isFalse);
    await c.close();
  });

  group('InvoiceAuditCubit', () {
    blocTest<InvoiceAuditCubit, InvoiceAuditState>(
      'no corrections is empty',
      build: () => InvoiceAuditCubit(server, const SaleInvoiceId(500)),
      act: (c) => c.load(),
      expect: () => const [
        InvoiceAuditState.loading(),
        InvoiceAuditState.empty(),
      ],
    );

    blocTest<InvoiceAuditCubit, InvoiceAuditState>(
      'a Worker gets a permission failure',
      build: () =>
          InvoiceAuditCubit(_server(_worker), const SaleInvoiceId(500)),
      act: (c) => c.load(),
      expect: () => [
        const InvoiceAuditState.loading(),
        isA<InvoiceAuditFailure>().having(
          (s) => s.error.type,
          'type',
          ApiErrorType.permission,
        ),
      ],
    );
  });
}
