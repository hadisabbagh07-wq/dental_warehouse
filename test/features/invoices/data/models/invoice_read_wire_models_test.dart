import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_read_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoice_actions_request.dart';
import 'package:flutter_test/flutter_test.dart';

import 'invoice_wire_models_test.dart' show invoiceJson;

Map<String, Object?> rowJson([Map<String, Object?> o = const {}]) => {
  'id': 497,
  'number': 'S-000497',
  'created_at': '2026-12-08T12:00:00Z',
  'currency': 'SYP',
  'payment_type': 'partial',
  'total_minor': 1170000,
  'return_status': 'partially_returned',
  'customer': {'id': 3, 'name': 'أحمد السيد'},
  ...o,
};

Map<String, Object?> returnJson([Map<String, Object?> o = const {}]) => {
  'id': 31,
  'number': 'R-000031',
  'created_at': '2026-12-09T10:00:00Z',
  'lines': [
    {'line_id': 9003, 'quantity': 1},
  ],
  'amount_minor': 4000,
  'debt_reduction_minor': 3000,
  'cash_refund_minor': 1000,
  ...o,
};

Map<String, Object?> detailsJson([Map<String, Object?> o = const {}]) => {
  'invoice': invoiceJson(),
  'line_states': [
    {'line_id': 9003, 'returned_quantity': 1},
  ],
  'remaining_debt_minor': 2000,
  'returns': [returnJson()],
  ...o,
};

void main() {
  group('InvoiceSummaryResponseModel', () {
    test('maps a row', () {
      final s = InvoiceSummaryResponseModel.fromJson(rowJson()).toSummary();
      expect(s.number, 'S-000497');
      expect(s.total, const Money.syp(1170000));
      expect(s.returnStatus, ReturnStatus.partial);
      expect(s.customer?.name, 'أحمد السيد');
      expect(
        InvoiceSummaryResponseModel.fromSummary(s).toJson(),
        rowJson({'created_at': '2026-12-08T12:00:00.000Z'}),
      );
    });

    for (final (field, value) in [
      ('id', 0),
      ('number', ' '),
      ('created_at', 'yesterday'),
      ('currency', 'EUR'),
      ('payment_type', 'cheque'),
      ('return_status', 'lost'),
      ('total_minor', -1),
      ('customer', {'id': 0, 'name': 'x'}),
    ]) {
      test('a bad $field is invalid data', () {
        expect(
          () =>
              InvoiceSummaryResponseModel.fromJson(rowJson({field: value}))
                  .toSummary(),
          throwsA(isA<InvalidDataException>()),
        );
      });
    }

    test('a page carries hasMore from meta', () {
      final page = InvoicePageResponseModel.fromJson({
        'data': [rowJson()],
        'meta': {
          'current_page': 1,
          'last_page': 2,
          'per_page': 20,
          'total': 21,
        },
      }).toPage();
      expect(page.invoices, hasLength(1));
      expect(page.hasMore, isTrue);
    });
  });

  group('InvoiceDetailsResponseModel', () {
    test('maps lines, debt and returns in the invoice currency', () {
      final d = InvoiceDetailsResponseModel.fromJson(detailsJson()).toDetails();
      expect(d.lines.single.returnedQuantity, 1);
      expect(d.remainingDebt, const Money.usdCents(2000));
      expect(d.returns.single.cashRefund, const Money.usdCents(1000));
      expect(d.returnStatus, ReturnStatus.partial);
      expect(d.corrected, isFalse);
    });

    test('line states must match the lines and stay in range', () {
      for (final bad in [
        detailsJson({'line_states': <Object?>[]}),
        detailsJson({
          'line_states': [
            {'line_id': 9003, 'returned_quantity': 3},
          ],
        }),
        detailsJson({'remaining_debt_minor': -1}),
      ]) {
        expect(
          () => InvoiceDetailsResponseModel.fromJson(bad).toDetails(),
          throwsA(isA<InvalidDataException>()),
        );
      }
    });
  });

  group('SaleReturnResponseModel', () {
    test('the split must add up', () {
      expect(
        () => SaleReturnEnvelopeModel.fromJson({
          'data': returnJson({'cash_refund_minor': 999}),
          'currency': 'USD',
        }).toReturn(),
        throwsA(isA<InvalidDataException>()),
      );
      expect(
        () => SaleReturnEnvelopeModel.fromJson({
          'data': returnJson(),
          'currency': 'XYZ',
        }).toReturn(),
        throwsA(isA<InvalidDataException>()),
      );
      final r = SaleReturnEnvelopeModel.fromJson({
        'data': returnJson(),
        'currency': 'USD',
      }).toReturn();
      expect(r.amount, const Money.usdCents(4000));
    });
  });

  group('InvoiceAuditPageResponseModel', () {
    Map<String, Object?> entry([String reason = 'سبب']) => {
      'at': '2026-12-09T10:00:00Z',
      'by_name': 'مدير',
      'reason': reason,
      'before': {
        'payment_type': 'cash',
        'paid_minor': 100,
        'debt_added_minor': 0,
      },
      'after': {
        'payment_type': 'credit',
        'paid_minor': 0,
        'debt_added_minor': 100,
      },
    };

    test('maps entries; a blank reason is invalid', () {
      final e = InvoiceAuditPageResponseModel.fromJson({
        'currency': 'SYP',
        'data': [entry()],
      }).toEntries().single;
      expect(e.before.type, PaymentType.cash);
      expect(e.after.debtAdded, const Money.syp(100));
      expect(
        () => InvoiceAuditPageResponseModel.fromJson({
          'currency': 'SYP',
          'data': [entry(' ')],
        }).toEntries(),
        throwsA(isA<InvalidDataException>()),
      );
    });
  });

  group('requests', () {
    test('return and correction bodies', () {
      expect(
        SaleReturnRequest.fromPicks(const [(lineId: 9003, quantity: 2)])
            .toJson(),
        {
          'lines': [
            {'line_id': 9003, 'quantity': 2},
          ],
        },
      );
      expect(
        PaymentCorrectionRequest.fromPlan(
          const PaymentPlan.partial(Money.syp(500)),
          ' سبب ',
        ).toJson(),
        {
          'payment': {'type': 'partial', 'paid_minor': 500},
          'reason': 'سبب',
        },
      );
      expect(Currency.syp.code, 'SYP');
    });
  });
}
