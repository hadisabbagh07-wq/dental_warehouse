import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/sale_drafts.dart';
import '../repo/invoices_repo_contract_test.dart' show fakeServer;

final Set<Permission> _worker = defaultPermissionsFor(Role.worker);
final Set<Permission> _admin = defaultPermissionsFor(Role.admin);

InvoiceTotals _totals(SaleDraftModel d, Set<Permission> permissions) =>
    InvoiceCalculator(
      currency: d.currency,
      tier: d.tier,
      rate: d.rate,
      permissions: permissions,
    ).totals([for (final l in d.lines) l.toInvoiceLine()]);

void main() {
  late FakeInvoicesRepo server;
  late FakeProductsRepo catalog;

  void serve(Set<Permission> permissions) {
    final f = fakeServer(permissions);
    server = f.server;
    catalog = f.catalog;
  }

  setUp(() => serve(_worker));

  SaleCheckoutCubit build() => SaleCheckoutCubit(server, server);

  Future<SaleCheckoutCubit> opened(
    SaleDraftModel draft, {
    Set<Permission>? permissions,
  }) async {
    final c = build();
    await c.update(draft, _totals(draft, permissions ?? _worker));
    return c;
  }

  final cashDraft = savedDraft();
  final cashTotal = _totals(cashDraft, _worker).total;

  group('payment type', () {
    test('cash without a customer is paid in full and can be saved', () async {
      final c = await opened(cashDraft);
      expect(
        c.state.settlement,
        PaymentSettled(
          paid: cashTotal,
          debtAdded: const Money.zero(Currency.syp),
        ),
      );
      expect(c.state.credit, const CreditCheck.none());
      expect(c.state.canSave, isTrue);
    });

    test('credit and partial need a customer', () async {
      final c = await opened(cashDraft);
      await c.setType(PaymentType.credit);
      expect(
        c.state.settlement,
        const PaymentRejected({PaymentIssue.customerRequired}),
      );
      expect(c.state.canSave, isFalse);
      await c.setType(PaymentType.partial);
      expect(
        (c.state.settlement! as PaymentRejected).issues,
        contains(PaymentIssue.customerRequired),
      );
    });

    test(
      'partial: the paid amount must be above zero and below the total',
      () async {
        final c = await opened(savedDraft(customer: laila));
        await c.setType(PaymentType.partial);
        await c.setPaidText('0');
        expect((c.state.settlement! as PaymentRejected).issues, {
          PaymentIssue.paidNotPositive,
        });
        await c.setPaidText(AmountInput.format(cashTotal));
        expect((c.state.settlement! as PaymentRejected).issues, {
          PaymentIssue.paidNotBelowTotal,
        });
        await c.setPaidText('12x');
        expect(c.state.paidError, AmountError.invalid);
        expect(c.state.canSave, isFalse);
        await c.setPaidText('100000');
        expect(c.state.paidError, isNull);
        expect(
          c.state.settlement,
          PaymentSettled(
            paid: const Money.syp(100000),
            debtAdded: cashTotal - const Money.syp(100000),
          ),
        );
      },
    );
  });

  group('credit warning (D2)', () {
    final usd = savedDraft(currency: Currency.usd, customer: laila);

    blocTest<SaleCheckoutCubit, SaleCheckoutState>(
      'checking, then exceeded without figures for a Worker',
      build: build,
      act: (c) async {
        await c.update(usd, _totals(usd, _worker));
        await c.setType(PaymentType.credit);
      },
      skip: 1,
      expect: () => [
        isA<SaleCheckoutState>().having(
          (s) => s.credit,
          'credit',
          const CreditCheck.checking(),
        ),
        isA<SaleCheckoutState>().having(
          (s) => s.credit,
          'credit',
          const CreditCheck.exceeded(),
        ),
      ],
    );

    test('an Admin also sees the limit and the amount over', () async {
      serve(_admin);
      final c = await opened(usd, permissions: _admin);
      await c.setType(PaymentType.credit);
      final total = _totals(usd, _admin).total;
      // Laila: limit $800, owes $650, so $150 of room.
      expect(
        c.state.credit,
        CreditCheck.exceeded(
          limit: const Money.usdCents(80000),
          over: total - const Money.usdCents(15000),
        ),
      );
      expect(c.state.canSave, isTrue, reason: 'a warning, never a block');
    });

    test('within the limit: no warning; read once per customer', () async {
      final small = savedDraft(
        currency: Currency.usd,
        customer: laila,
        lines: [draftLine(11)],
      );
      final c = await opened(small);
      await c.setType(PaymentType.credit);
      expect(c.state.credit, const CreditCheck.ok());
      server.offline = true;
      await c.setType(PaymentType.cash);
      await c.setType(PaymentType.credit);
      expect(c.state.credit, const CreditCheck.ok(), reason: 'cached');
    });

    test('the status cannot be read: unavailable, still savable', () async {
      final c = await opened(usd);
      server.offline = true;
      await c.setType(PaymentType.credit);
      expect(c.state.credit, const CreditCheck.unavailable());
      expect(c.state.canSave, isTrue);
    });
  });

  group('save', () {
    test('a double tap makes one invoice', () async {
      final c = await opened(cashDraft);
      await Future.wait([c.save(), c.save()]);
      expect(c.state.saved, isNotNull);
      expect(c.state.saving, isFalse);
      // Composite A3 had 6 and the sale took 6, once.
      expect(catalog.peek(const ProductId(2))!.stockQuantity, 0);
      expect(c.state.canSave, isFalse);
      await c.save();
      expect(catalog.peek(const ProductId(1))!.stockQuantity, 38);
    });

    test(
      'the draft key is sent: a retry after a lost answer replays',
      () async {
        final first = await opened(cashDraft);
        await first.save();
        final again = await opened(cashDraft);
        await again.save();
        expect(again.state.saved, first.state.saved);
        expect(catalog.peek(const ProductId(1))!.stockQuantity, 38);
      },
    );

    blocTest<SaleCheckoutCubit, SaleCheckoutState>(
      'offline: the error, no rejection, savable again',
      build: build,
      act: (c) async {
        await c.update(cashDraft, _totals(cashDraft, _worker));
        server.offline = true;
        await c.save();
      },
      skip: 1,
      expect: () => [
        isA<SaleCheckoutState>().having((s) => s.saving, 'saving', isTrue),
        isA<SaleCheckoutState>()
            .having((s) => s.saving, 'saving', isFalse)
            .having((s) => s.error?.type, 'error', ApiErrorType.network)
            .having((s) => s.rejection, 'rejection', isNull)
            .having((s) => s.canSave, 'canSave', isTrue),
      ],
    );

    test('rate_changed is a rejection; a new draft clears it', () async {
      final c = await opened(cashDraft);
      server.serverRate = 13500;
      await c.save();
      expect(c.state.rejection?.rateChanged, isTrue);
      expect(c.state.saved, isNull);
      final relocked = cashDraft.copyWith(rate: ExchangeRate(13500));
      await c.update(relocked, _totals(relocked, _worker));
      expect(c.state.error, isNull);
      expect(c.state.rejection, isNull);
      await c.save();
      expect(c.state.saved?.rate, ExchangeRate(13500));
    });

    test('lines refused by the server are read by index', () async {
      final c = await opened(cashDraft);
      catalog.takeStock(const ProductId(2), 3);
      await c.save();
      expect(c.state.rejection?.lines.keys, [1]);
      expect(c.state.saved, isNull);
    });

    test('the same draft again keeps the error', () async {
      final c = await opened(cashDraft);
      server.offline = true;
      await c.save();
      await c.update(cashDraft, _totals(cashDraft, _worker));
      expect(c.state.error, isNotNull);
    });
  });
}
