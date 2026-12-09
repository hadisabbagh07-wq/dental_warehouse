@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle, workerToken;
import '../../../../../helpers/sale_app.dart';
import '../../../../../helpers/sale_drafts.dart';

/// The payment sheet (each payment type, the credit warning for each
/// role, every save error) and the receipt. These images are the PR
/// screenshots. Generate on Linux only:
/// flutter test --update-goldens --tags golden
void main() {
  Future<void> shoot(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  /// Opens the sheet on [draft] (closing the restored-draft banner).
  Future<SaleApp> openSheet(
    WidgetTester tester, {
    String token = workerToken,
    bool dark = false,
    SaleDraftModel? draft,
    void Function(SaleApp app)? setup,
  }) async {
    final app = await pumpSaleApp(
      tester,
      token: token,
      dark: dark,
      draft: draft ?? savedDraft(),
      setup: setup,
    );
    await tester.tap(find.byTooltip('إغلاق'));
    await settle(tester);
    await tester.tap(find.widgetWithText(AppButton, 'حفظ وطباعة'));
    await settle(tester);
    return app;
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await settle(tester);
  }

  Future<void> typePaid(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.widgetWithText(AppTextField, 'المبلغ المدفوع'),
        matching: find.byType(EditableText),
      ),
      text,
    );
    await settle(tester);
    // Hide the cursor's blink from the image.
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
  }

  final usdLaila = savedDraft(currency: Currency.usd, customer: laila);

  for (final (role, token) in [
    ('worker', workerToken),
    ('admin', adminToken),
  ]) {
    for (final (theme, dark) in [('light', false), ('dark', true)]) {
      testWidgets('payment cash $role $theme', (tester) async {
        await openSheet(tester, token: token, dark: dark);
        await shoot(tester, 'payment_cash_${role}_$theme');
      });

      testWidgets('receipt $role $theme', (tester) async {
        await openSheet(
          tester,
          token: token,
          dark: dark,
          draft: savedDraft(
            customer: laila,
            lines: [
              draftLine(1, quantity: 2, price: const Money.syp(560000)),
              draftLine(11, quantity: 3),
            ],
          ),
        );
        await tap(tester, 'جزئي');
        await typePaid(tester, '500000');
        await tap(tester, 'حفظ بدفعة جزئية وطباعة');
        await shoot(tester, 'receipt_${role}_$theme');
        if (role == 'admin' && !dark) {
          await tester.scrollUntilVisible(
            find.text('شكراً لتعاملكم'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await settle(tester);
          await shoot(tester, 'receipt_totals_admin_light');
        }
      });
    }

    testWidgets('credit warning $role', (tester) async {
      await openSheet(tester, token: token, draft: usdLaila);
      await tap(tester, 'دين');
      await shoot(tester, 'payment_warning_${role}_light');
    });
  }

  testWidgets('credit warning admin dark', (tester) async {
    await openSheet(tester, token: adminToken, dark: true, draft: usdLaila);
    await tap(tester, 'دين');
    await shoot(tester, 'payment_warning_admin_dark');
  });

  testWidgets('credit without a customer', (tester) async {
    await openSheet(tester);
    await tap(tester, 'دين');
    await shoot(tester, 'payment_credit_no_customer_light');
  });

  testWidgets('credit with a customer', (tester) async {
    await openSheet(tester, draft: savedDraft(customer: laila));
    await tap(tester, 'دين');
    await shoot(tester, 'payment_credit_light');
  });

  testWidgets('partial', (tester) async {
    await openSheet(tester, draft: savedDraft(customer: laila));
    await tap(tester, 'جزئي');
    await typePaid(tester, '1000000');
    await shoot(tester, 'payment_partial_light');
  });

  testWidgets('partial, amount too high, dark', (tester) async {
    await openSheet(tester, dark: true, draft: savedDraft(customer: laila));
    await tap(tester, 'جزئي');
    await typePaid(tester, '99999999');
    await shoot(tester, 'payment_partial_error_dark');
  });

  testWidgets('customer picker', (tester) async {
    await openSheet(tester);
    await tap(tester, 'اختيار زبون');
    await shoot(tester, 'payment_customer_picker_light');
  });

  testWidgets('error: stock taken meanwhile', (tester) async {
    final app = await openSheet(tester);
    app.catalog.takeStock(const ProductId(2), 3);
    await tap(tester, 'حفظ نقداً وطباعة');
    await shoot(tester, 'payment_error_stock_light');
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('الكمية أكثر من المتوفر الآن'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await shoot(tester, 'sale_line_rejected_light');
  });

  testWidgets('error: below cost (Worker)', (tester) async {
    await openSheet(
      tester,
      draft: savedDraft(
        lines: [
          draftLine(1, quantity: 2, price: const Money.syp(400000)),
          draftLine(11, quantity: 3),
        ],
      ),
    );
    await tap(tester, 'حفظ نقداً وطباعة');
    await shoot(tester, 'payment_error_below_cost_light');
  });

  testWidgets('error: rate changed', (tester) async {
    final app = await openSheet(tester);
    app.invoices.serverRate = 13500;
    await tap(tester, 'حفظ نقداً وطباعة');
    await shoot(tester, 'payment_error_rate_light');
  });

  testWidgets('error: offline, dark', (tester) async {
    final app = await openSheet(tester, dark: true);
    app.invoices.offline = true;
    await tap(tester, 'حفظ نقداً وطباعة');
    await shoot(tester, 'payment_error_offline_dark');
  });

  testWidgets('receipt opened without its invoice', (tester) async {
    await pumpSaleApp(tester);
    appRouter(tester).go('/invoices/7/receipt');
    await settle(tester);
    await shoot(tester, 'receipt_missing_light');
  });
}
