@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart'
    show adminToken, settle, workerToken;
import '../../../../../helpers/invoices_app.dart';

/// Debts on the Laravel invoices: "تسديد دين" on 498 (1,755,000 left),
/// paying part, paying the whole remaining, paying more than is left (the
/// server's message), a worker paying, the payment receipt, and a
/// customer's account for the admin (customer 2: 500 past due, store
/// credit from return 1). These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> shoot(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Finder button(String label) => find.widgetWithText(AppButton, label);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> confirm(WidgetTester tester) => tap(
    tester,
    find.descendant(
      of: find.byType(ConfirmDialog),
      matching: find.widgetWithText(AppButton, 'تسجيل الدفعة'),
    ),
  );

  Future<void> openPayment(
    WidgetTester tester, {
    String token = adminToken,
    bool dark = false,
  }) async {
    await pumpInvoicesApp(
      tester,
      token: token,
      dark: dark,
      location: '/invoices/498',
      push: true,
    );
    await tap(tester, button('تسديد دين'));
  }

  Future<void> type(WidgetTester tester, String amount) async {
    await tester.enterText(find.byType(MoneyField), amount);
    await settle(tester);
  }

  Future<void> submit(WidgetTester tester) async {
    await tap(tester, button('تسجيل الدفعة').last);
    await confirm(tester);
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('the form $theme', (tester) async {
      await openPayment(tester, dark: dark);
      await shoot(tester, 'debt_pay_$theme');
    });
  }

  testWidgets('part of the debt, before the confirm', (tester) async {
    await openPayment(tester);
    await type(tester, '500000');
    await shoot(tester, 'debt_pay_part_light');
    await tap(tester, button('تسجيل الدفعة').last);
    await shoot(tester, 'debt_pay_confirm_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('the receipt after part of the debt $theme', (tester) async {
      await openPayment(tester, dark: dark);
      await type(tester, '500000');
      await submit(tester);
      await shoot(tester, 'debt_receipt_part_$theme');
    });
  }

  testWidgets('the whole remaining, in dollars', (tester) async {
    await openPayment(tester);
    await tap(tester, find.text('دولار').last);
    await tap(tester, button('كامل المتبقي'));
    await shoot(tester, 'debt_pay_full_light');
    await submit(tester);
    await shoot(tester, 'debt_receipt_full_light');
  });

  testWidgets('after paying it all, the invoice is paid', (tester) async {
    await openPayment(tester);
    await tap(tester, button('كامل المتبقي'));
    await submit(tester);
    await tap(tester, button('تم'));
    await tester.fling(
      find.byType(Scrollable).last,
      const Offset(0, 3000),
      3000,
    );
    await shoot(tester, 'invoice_details_paid_after_debt_light');
  });

  testWidgets("more than the remaining: the server's message", (tester) async {
    await openPayment(tester);
    await type(tester, '2000000');
    await submit(tester);
    await shoot(tester, 'debt_pay_overpay_light');
  });

  testWidgets('worker: pays their own invoice', (tester) async {
    await openPayment(tester, token: workerToken);
    await type(tester, '500000');
    await shoot(tester, 'debt_pay_worker_light');
  });

  testWidgets('a 403 on the payment (if Laravel ever sends one)', (
    tester,
  ) async {
    await openPayment(tester, token: workerToken);
    await type(tester, '500000');
    (sl<DebtsRepo>() as FakeSalesRepo).failure = const ApiError(
      ApiErrorType.permission,
      statusCode: 403,
      code: 'forbidden',
      message: 'غير مصرح',
    );
    await submit(tester);
    await shoot(tester, 'debt_pay_forbidden_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('customer account for the admin $theme', (tester) async {
      await pumpInvoicesApp(
        tester,
        token: adminToken,
        dark: dark,
        location: '/customers/2',
        push: true,
      );
      await tap(tester, button('عرض حساب الزبون'));
      await shoot(tester, 'customer_account_admin_$theme');
    });
  }

  testWidgets("customer account: a worker's link answers 403", (tester) async {
    await pumpInvoicesApp(tester, location: '/customers/2/account', push: true);
    await shoot(tester, 'customer_account_forbidden_light');
  });
}
