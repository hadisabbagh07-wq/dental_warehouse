import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';

import 'api_fixtures.dart';

final _paid =
    apiData('08_invoice_sale_flow/11_finalize_full_syp__success_200')!
        as Map<String, Object?>;

/// The paid sale of the API collection with [changes] on top.
InvoiceModel receiptInvoice([Map<String, Object?> changes = const {}]) =>
    InvoiceModel.fromJson({..._paid, ...changes});

/// Its first line with [changes] on top.
Map<String, Object?> receiptItem([Map<String, Object?> changes = const {}]) => {
  ...(_paid['items']! as List<Object?>).first! as Map<String, Object?>,
  ...changes,
};

/// A sale with one line per entry of [lines]: name, quantity and the unit
/// price in SYP and in US cents.
InvoiceModel saleOf(
  List<(String, int, int, int)> lines, {
  Map<String, Object?> changes = const {},
}) {
  Map<String, Object?> money(int syp, int cents) => {
    'syp': syp,
    'usd': cents / 100,
  };
  final total = lines.fold((
    syp: 0,
    cents: 0,
  ), (sum, l) => (syp: sum.syp + l.$2 * l.$3, cents: sum.cents + l.$2 * l.$4));
  return receiptInvoice({
    'notes': null,
    'items': [
      for (final (n, (name, quantity, syp, cents)) in lines.indexed)
        receiptItem({
          'id': n + 1,
          'product_id': n + 1,
          'product_name': name,
          'quantity': quantity,
          'adjusted_unit_price': money(syp, cents),
          'adjusted_line_total': money(quantity * syp, quantity * cents),
        }),
    ],
    'totals': {'adjusted': money(total.syp, total.cents)},
    'payment': {
      'status': 'paid',
      'paid': money(total.syp, total.cents),
      'due': money(0, 0),
      'is_overdue': false,
    },
    ...changes,
  });
}

const _lines = [
  ('رؤوس إرواء', 1, 950, 714),
  ('أقماع بروتيبر HTM مقاس F2 طول 25 مم', 1, 525, 395),
  ('قفازات فحص نتريل مقاس وسط (علبة 100)', 1, 600, 451),
  ('كمامات', 1, 275, 207),
  ('شانات صينية 100 قطعة', 1, 800, 602),
];

/// Five lines, 3,150 SYP in all, paid.
InvoiceModel normalSale([Map<String, Object?> changes = const {}]) =>
    saleOf(_lines, changes: changes);

/// A sale of [lines] different products, some with long names and some
/// with large amounts.
InvoiceModel longInvoice(int lines) => saleOf([
  for (var n = 1; n <= lines; n++)
    switch (n % 4) {
      1 => (
        'كومبوزيت ضوئي فيلتك Z350 XT لون A2 سرنجة 4 غ - رقم $n',
        2,
        5850,
        4398,
      ),
      2 => ('كرسي أسنان كهربائي رقم $n', 1, 1588000, 1194000),
      _ => ('منتج رقم $n', n, 230, 173),
    },
]);

/// A sale left as a debt after a first payment of $5.
InvoiceModel debtInvoice() => normalSale({
  'payment': {
    'status': 'partial',
    'paid': {'usd': 5, 'syp': 665},
    'due': {'usd': 18.69, 'syp': 2485},
    'is_overdue': false,
  },
});

/// [normalSale] with one line per kind of unit: a box, a piece and a
/// product without units.
InvoiceModel unitsSale() {
  final sale = normalSale().toJson();
  final items = sale['items']! as List<Object?>;
  const units = [('علبة', 10), ('قطعة', 1)];
  return InvoiceModel.fromJson({
    ...sale,
    'items': [
      for (final (i, item) in items.indexed)
        {
          ...item! as Map<String, Object?>,
          if (i < units.length) ...{
            'unit_name': units[i].$1,
            'unit_factor': units[i].$2,
          },
        },
    ],
  });
}

/// The invoice written after a return, in place of `INV-202612-00007`.
InvoiceModel reissuedInvoice() => saleOf(
  _lines.sublist(2),
  changes: const {
    'reissue': {
      'reason': 'return',
      'replaces': {'id': 7, 'invoice_number': 'INV-202612-00007'},
      'replaced_by': null,
    },
  },
);

PaymentModel receiptPayment({String method = 'cash'}) => PaymentModel.fromJson({
  'id': 12,
  'currency': 'usd',
  'amount': 5,
  'value': const {'usd': 5, 'syp': 665},
  'exchange_rate': 133,
  'method': method,
  'paid_at': '2026-12-09T22:30:00Z',
});
