import 'package:dental_warehouse/core/constants/design/k_receipt.dart';
import 'package:dental_warehouse/core/constants/design/receipt_branding.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/app_typography.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_receipt_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_paper_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/pump_component.dart';
import '../../../../helpers/receipts.dart';

/// Words that must never reach the paper (Saleh, 2026-12-25).
final _never = RegExp(
  'البائع|سامر|'
  'طبيب|طالب|صيدلي|عموم|سعر|نقداً|بطاقة|تحويل|طريقة الدفع|وسيلة الدفع|يعادل',
);

void main() {
  Future<void> pumpSale(
    WidgetTester tester,
    InvoiceModel invoice, {
    Currency currency = Currency.syp,
    ReceiptBranding branding = ReceiptBranding.shop,
    bool dark = false,
  }) => tester.pumpComponent(
    ReceiptPaperWidget(
      child: ReceiptWidget(
        invoice: invoice,
        currency: currency,
        branding: branding,
      ),
    ),
    dark: dark,
  );

  Future<void> pumpPayment(
    WidgetTester tester,
    PaymentModel payment, {
    InvoiceModel? invoice,
  }) => tester.pumpComponent(
    ReceiptPaperWidget(
      child: PaymentReceiptWidget(payment: payment, invoice: invoice),
    ),
  );

  test('the receipt text is about 15% smaller than the app text', () {
    final app = AppTypography.withColors(
      ink: Colors.black,
      muted: Colors.black,
    );
    for (final (paper, screen) in [
      (KReceipt.name, app.display),
      (KReceipt.number, app.headline),
      (KReceipt.title, app.title),
      (KReceipt.body, app.body),
      (KReceipt.strong, app.bodyStrong),
      (KReceipt.small, app.label),
    ]) {
      expect(paper.fontSize! / screen.fontSize!, closeTo(0.85, 0.05));
      // 12 points are 21.6 dots, 2.7 mm, on the 80 mm roll.
      expect(paper.fontSize, greaterThanOrEqualTo(12));
    }
  });

  group('sale receipt', () {
    testWidgets('prints the shop from ReceiptBranding', (tester) async {
      const shop = ReceiptBranding.shop;
      await pumpSale(tester, normalSale());
      for (final text in [
        shop.name,
        shop.tagline,
        shop.phone,
        shop.address,
        shop.returnPolicy,
        shop.signature,
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      for (final number in ['104010572377', '88913']) {
        expect(find.textContaining(number), findsOneWidget);
      }
    });

    testWidgets('leaves out what the branding does not have', (tester) async {
      await pumpSale(
        tester,
        normalSale(),
        branding: const ReceiptBranding(name: 'متجر'),
      );
      expect(find.text('متجر'), findsOneWidget);
      expect(find.text(''), findsNothing);
    });

    testWidgets('says who and when, in Damascus time', (tester) async {
      await pumpSale(
        tester,
        normalSale({'finalized_at': '2026-12-09T22:30:00Z'}),
      );
      expect(find.text('مبيعات'), findsOneWidget);
      expect(find.text('INV-202612-00013'), findsOneWidget);
      expect(find.text('السيد: د. ياسر عبد الله'), findsOneWidget);
      expect(find.text('التاريخ: \u206610-12-2026\u2069'), findsOneWidget);
      expect(find.text('01:30'), findsOneWidget);
    });

    testWidgets('a sale without a customer says زبون عابر', (tester) async {
      await pumpSale(tester, normalSale({'customer': null}));
      expect(find.text('السيد: زبون عابر'), findsOneWidget);
    });

    testWidgets('البيان shows only for a note', (tester) async {
      await pumpSale(tester, normalSale({'notes': 'تسليم بكرا'}));
      expect(find.text('البيان: تسليم بكرا'), findsOneWidget);
      for (final none in [null, '  ']) {
        await pumpSale(tester, normalSale({'notes': none}));
        expect(find.textContaining('البيان'), findsNothing);
      }
    });

    testWidgets('columns run right to left, amounts in SYP', (tester) async {
      await pumpSale(tester, saleOf([('كفوف', 5, 1250, 940)]));
      final columns = [
        for (final title in ['الصنف', 'الكمية', 'الإفرادي', 'الإجمالي'])
          tester.getCenter(find.text(title)).dx,
      ];
      expect(columns, [...columns]..sort((a, b) => b.compareTo(a)));
      expect(find.text('5'), findsOneWidget);
      expect(find.text('1,250'), findsOneWidget);
      expect(find.text('6,250'), findsNWidgets(3), reason: 'line, sum, net');
    });

    testWidgets('a USD invoice has two decimals and dollar words', (
      tester,
    ) async {
      await pumpSale(
        tester,
        saleOf([('كفوف', 1, 3260, 2450)]),
        currency: Currency.usd,
      );
      expect(find.text(r'$24.50'), findsNWidgets(4));
      expect(
        find.text('فقط أربعة وعشرون دولاراً أمريكياً وخمسون سنتاً لا غير'),
        findsOneWidget,
      );
    });

    testWidgets('a long name wraps whole and keeps its place', (tester) async {
      const name = 'كومبوزيت ضوئي فيلتك Z350 XT لون A2 سرنجة أربعة غرامات';
      await pumpSale(tester, saleOf([(name, 1, 1588000, 1194000)]));
      final text = find.text(name);
      expect(tester.widget<Text>(text).maxLines, isNull);
      expect(tester.getSize(text).height, greaterThan(30));
      expect(tester.getSize(text).width, greaterThan(80));
    });

    testWidgets('a paid sale shows المجموع and الصافي only', (tester) async {
      await pumpSale(tester, normalSale());
      expect(find.text('المجموع'), findsOneWidget);
      expect(find.text('الصافي'), findsOneWidget);
      expect(find.text('المدفوع'), findsNothing);
      expect(find.text('الباقي'), findsNothing);
      expect(find.text('الخصم'), findsNothing);
      expect(
        find.text('فقط ثلاثة آلاف ومائة وخمسون ليرة سورية لا غير'),
        findsOneWidget,
      );
    });

    testWidgets('a debt adds المدفوع and الباقي, in dollars', (tester) async {
      await pumpSale(tester, debtInvoice(), currency: Currency.usd);
      expect(find.text('المدفوع'), findsOneWidget);
      expect(find.text(r'$5.00'), findsOneWidget);
      expect(find.text('الباقي'), findsOneWidget);
      expect(find.text(r'$18.69'), findsOneWidget);
    });

    testWidgets('a return says مرتجع and the invoice it replaces', (
      tester,
    ) async {
      await pumpSale(tester, reissuedInvoice());
      expect(find.text('مرتجع'), findsOneWidget);
      expect(find.text('مبيعات'), findsNothing);
      expect(find.text('بدل الفاتورة رقم INV-202612-00007'), findsOneWidget);
    });

    testWidgets('a replaced invoice says which one took its place', (
      tester,
    ) async {
      await pumpSale(
        tester,
        normalSale({
          'status': 'replaced',
          'reissue': {
            'reason': 'return',
            'replaces': null,
            'replaced_by': {'id': 9, 'invoice_number': 'INV-NEW-9'},
          },
        }),
      );
      expect(find.text('مبيعات'), findsOneWidget);
      expect(find.text('استُبدلت بالفاتورة INV-NEW-9'), findsOneWidget);
    });

    testWidgets(
      'never prints the seller, a price name, the rate, the method or a cost',
      (tester) async {
        await pumpSale(
          tester,
          receiptInvoice({
            'exchange_rate': 88888,
            'items': [
              receiptItem({'cost_price': 77777, 'unit_cost': 77777}),
            ],
          }),
        );
        expect(find.textContaining(_never), findsNothing);
        expect(find.textContaining(RegExp('77,?777|88,?888')), findsNothing);
      },
    );

    testWidgets('is light in the dark app too', (tester) async {
      await pumpSale(tester, normalSale(), dark: true);
      final context = tester.element(find.byType(ReceiptWidget));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(context.colors.surface, Colors.white);
    });
  });

  group('debt payment receipt', () {
    testWidgets('shows the customer, what was paid and what is left', (
      tester,
    ) async {
      await pumpPayment(tester, receiptPayment(), invoice: debtInvoice());
      expect(find.text('تسديد دين'), findsOneWidget);
      expect(find.text('السيد: د. ياسر عبد الله'), findsOneWidget);
      expect(find.text('التاريخ: \u206610-12-2026\u2069'), findsOneWidget);
      expect(find.text(r'$5.00'), findsOneWidget);
      expect(find.text(r'$18.69'), findsOneWidget);
      expect(find.text('فقط خمسة دولارات أمريكية لا غير'), findsOneWidget);
      expect(find.text('INV-202612-00013'), findsOneWidget);
    });

    testWidgets('never shows how it was paid', (tester) async {
      for (final method in ['cash', 'card', 'bank_transfer']) {
        await pumpPayment(
          tester,
          receiptPayment(method: method),
          invoice: debtInvoice(),
        );
        expect(find.textContaining(_never), findsNothing);
      }
    });

    testWidgets('says when the invoice is paid off', (tester) async {
      await pumpPayment(tester, receiptPayment(), invoice: normalSale());
      expect(find.text('سُدّدت الفاتورة بالكامل'), findsOneWidget);
    });

    testWidgets('without the invoice says where to see the rest', (
      tester,
    ) async {
      await pumpPayment(tester, receiptPayment());
      expect(find.text('الباقي'), findsNothing);
      expect(
        find.text('افتح الفاتورة لمعرفة المتبقي بعد الدفعة.'),
        findsOneWidget,
      );
    });
  });
}
