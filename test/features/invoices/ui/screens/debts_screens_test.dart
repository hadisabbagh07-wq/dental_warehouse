import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appLocation, appRouter, settle;
import '../../../../helpers/invoices_app.dart';

// Arabic copy the user sees (app_ar.arb).
const _payDebt = 'تسديد دين';
const _submit = 'تسجيل الدفعة';
const _whole = 'كامل المتبقي';
const _receipt = 'إيصال دفعة';
const _paidOff = 'سُدّدت الفاتورة بالكامل';
const _overpay = 'المبلغ أكبر من المتبقي على الفاتورة.';
const _account = 'عرض حساب الزبون';

Finder _button(String label) => find.widgetWithText(AppButton, label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _confirm(WidgetTester tester) => _tap(
  tester,
  find.descendant(
    of: find.byType(ConfirmDialog),
    matching: find.widgetWithText(AppButton, _submit),
  ),
);

FakeSalesRepo get _server => sl<DebtsRepo>() as FakeSalesRepo;

Future<void> _openPayment(
  WidgetTester tester, {
  String token = adminToken,
  int id = 498,
}) async {
  await pumpInvoicesApp(
    tester,
    token: token,
    location: '/invoices/$id',
    push: true,
  );
  await _tap(tester, _button(_payDebt));
}

Future<void> _type(WidgetTester tester, String amount) async {
  await tester.enterText(find.byType(MoneyField), amount);
  await settle(tester);
}

void main() {
  testWidgets('admin pays part: the confirm shows the amount, the receipt '
      'the new remaining, the invoice keeps its number', (tester) async {
    await _openPayment(tester);
    expect(find.text('1,755,000 ل.س'), findsWidgets);
    await _type(tester, '500000');
    await _tap(tester, _button(_submit).last);
    expect(find.text('تسجيل دفعة 500,000 ل.س؟'), findsOneWidget);
    await _confirm(tester);

    expect(find.text(_receipt), findsWidgets);
    expect(find.text('INV-202612-00498'), findsOneWidget);
    expect(find.text(r'$96.54'), findsOneWidget);
    expect(find.text(_paidOff), findsNothing);
    final due = (await _server.invoice(498)).dataOrNull!.payment.due;
    expect(due.syp.toDecimalString(), '1255000');

    await _tap(tester, _button('تم'));
    expect(find.text('فاتورة INV-202612-00498'), findsOneWidget);
    expect(find.text('1,255,000 ل.س'), findsWidgets);
    expect(_button(_payDebt), findsOneWidget);
  });

  testWidgets('the whole remaining clears the invoice; no more "تسديد دين"', (
    tester,
  ) async {
    await _openPayment(tester);
    await _tap(tester, _button(_whole));
    expect(find.text('1,755,000'), findsOneWidget);
    await _tap(tester, _button(_submit).last);
    await _confirm(tester);
    expect(find.text(_paidOff), findsOneWidget);
    await _tap(tester, _button('تم'));
    expect(_button(_payDebt), findsNothing);
    expect(find.text('مدفوعة', skipOffstage: false), findsWidgets);
  });

  testWidgets("more than the remaining: the server's message under the "
      'field, nothing recorded', (tester) async {
    await _openPayment(tester);
    await _type(tester, '2000000');
    await _tap(tester, _button(_submit).last);
    await _confirm(tester);
    expect(find.text(_overpay), findsOneWidget);
    expect(find.text(_receipt), findsNothing);
    final due = (await _server.invoice(498)).dataOrNull!.payment.due;
    expect(due.syp.toDecimalString(), '1755000');
    // A new amount clears it.
    await _type(tester, '1000');
    expect(find.text(_overpay), findsNothing);
  });

  testWidgets('cancel at the confirm sends nothing', (tester) async {
    await _openPayment(tester);
    await _type(tester, '1000');
    await _tap(tester, _button(_submit).last);
    await _tap(tester, find.text('إلغاء'));
    expect(find.byType(ConfirmDialog), findsNothing);
    final due = (await _server.invoice(498)).dataOrNull!.payment.due;
    expect(due.syp.toDecimalString(), '1755000');
  });

  testWidgets('a worker sees no "تسديد دين"; a link to it goes home', (
    tester,
  ) async {
    await pumpInvoicesApp(tester, location: '/invoices/498', push: true);
    expect(find.text('فاتورة INV-202612-00498'), findsOneWidget);
    expect(_button(_payDebt), findsNothing);
    appRouter(tester).go('/invoices/498/pay');
    await settle(tester);
    expect(find.byType(MoneyField), findsNothing);
  });

  testWidgets('a 403 on the payment names the action, offline says so; '
      'neither is retried', (tester) async {
    await _openPayment(tester);
    await _type(tester, '1000');
    _server.failure = const ApiError(ApiErrorType.permission);
    await _tap(tester, _button(_submit).last);
    await _confirm(tester);
    expect(find.text('تسديد الدين غير متاح لحسابك حالياً'), findsOneWidget);

    _server.failure = const ApiError(ApiErrorType.network);
    await _tap(tester, _button(_submit).last);
    await _confirm(tester);
    expect(find.text('تسديد الدين غير متاح لحسابك حالياً'), findsNothing);
    expect(find.text(_receipt), findsNothing);
  });

  for (final id in [502, 494, 496]) {
    testWidgets('no "تسديد دين" on $id (paid, replaced or cancelled)', (
      tester,
    ) async {
      await pumpInvoicesApp(
        tester,
        token: adminToken,
        location: '/invoices/$id',
        push: true,
      );
      expect(_button(_payDebt), findsNothing);
    });
  }

  testWidgets('no "تسديد دين" while a return waits for its reissue; back '
      'on the new invoice', (tester) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/498',
      push: true,
    );
    expect(_button(_payDebt), findsOneWidget);
    await _tap(tester, _button('إرجاع مواد'));
    await _tap(tester, _button('إرجاع'));
    await _tap(
      tester,
      find.descendant(
        of: find.byType(ConfirmDialog),
        matching: find.widgetWithText(AppButton, 'إرجاع'),
      ),
    );
    appRouter(tester).pop();
    await settle(tester);
    expect(find.text('متابعة إعادة الإصدار'), findsOneWidget);
    expect(_button(_payDebt), findsNothing);

    await _tap(tester, _button('متابعة إعادة الإصدار'));
    await _tap(tester, _button('إعادة إصدار الفاتورة'));
    await _tap(
      tester,
      find.descendant(
        of: find.byType(ConfirmDialog),
        matching: find.widgetWithText(AppButton, 'إعادة الإصدار'),
      ),
    );
    // The new invoice still owes the rest of the debt.
    expect(find.text('فاتورة INV-202612-00503'), findsOneWidget);
    expect(_button(_payDebt), findsOneWidget);
  });

  testWidgets('a link to pay a paid invoice says nothing is owed', (
    tester,
  ) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/502/pay',
      push: true,
    );
    expect(find.text('لا دين على هذه الفاتورة.'), findsOneWidget);
    expect(_button(_submit), findsNothing);
  });

  testWidgets('a payment receipt link without the payment shows an empty '
      'state', (tester) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/498/payment-receipt',
    );
    expect(find.text('لا توجد فاتورة لعرضها'), findsOneWidget);
  });

  testWidgets('admin: customer → account → an open invoice', (tester) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/customers/2',
      push: true,
    );
    await _tap(tester, _button(_account));
    expect(find.text('حساب د. ليلى حداد'), findsOneWidget);
    expect(find.text('INV-202612-00500'), findsOneWidget);
    expect(find.text('متأخرة'), findsOneWidget);
    await _tap(tester, find.text('INV-202612-00500'));
    expect(find.text('فاتورة INV-202612-00500'), findsOneWidget);
    expect(_button(_payDebt), findsOneWidget);

    // Paying it all from there empties the account's open invoices.
    await _tap(tester, _button(_payDebt));
    await _tap(tester, _button(_whole));
    await _tap(tester, _button(_submit).last);
    await _confirm(tester);
    await _tap(tester, _button('تم'));
    appRouter(tester).pop();
    await settle(tester);
    expect(find.text('حساب د. ليلى حداد'), findsOneWidget);
    expect(find.text('INV-202612-00500'), findsNothing);
    expect(find.text('لا فواتير مفتوحة على هذا الزبون.'), findsOneWidget);
  });

  testWidgets('worker: no account on customer details; a link goes home', (
    tester,
  ) async {
    await pumpInvoicesApp(tester, location: '/customers/2', push: true);
    expect(_button(_account), findsNothing);
    appRouter(tester).go('/customers/2/account');
    await settle(tester);
    expect(find.text('حساب الزبون متاح للمدير فقط.'), findsNothing);
    expect(appLocation(tester), '/');
  });
}
