import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/payment_status_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle;
import '../../../../helpers/invoices_app.dart';

// Arabic copy the user sees (app_ar.arb).
const _action = 'حالة الدفع';
const _markPaid = 'تسجيل الفاتورة مدفوعة';
const _markDebt = 'تحويل الفاتورة إلى دين';
const _confirm = 'تأكيد';
const _noCustomer = 'لا يمكن تحويل فاتورة بلا زبون إلى دين.';
const _alreadyPaid = 'الفاتورة مدفوعة بالكامل أصلاً.';

Finder _button(String label) => find.widgetWithText(AppButton, label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _confirmDialog(WidgetTester tester) => _tap(
  tester,
  find.descendant(
    of: find.byType(ConfirmDialog),
    matching: find.widgetWithText(AppButton, _confirm),
  ),
);

FakeSalesRepo get _server => sl<DebtsRepo>() as FakeSalesRepo;

Future<void> _open(WidgetTester tester, int id) async {
  await pumpInvoicesApp(
    tester,
    token: adminToken,
    location: '/invoices/$id',
    push: true,
  );
  await _tap(tester, _button(_action));
}

/// Back to the top of the invoice page (it keeps its scroll offset).
Future<void> _top(WidgetTester tester) async {
  await tester.fling(find.byType(Scrollable).last, const Offset(0, 3000), 3000);
  await settle(tester);
}

Future<InvoicePaymentInfoModel> _payment(int id) async =>
    (await _server.invoice(id)).dataOrNull!.payment;

void main() {
  testWidgets('admin marks a debt paid: the confirm shows the exact due '
      'amount and the method; the invoice page reloads paid', (tester) async {
    await _open(tester, 500);
    // A debt: only "مدفوعة", so no switch.
    expect(find.byType(SegmentedSwitch<PaymentStatusChange>), findsNothing);
    await _tap(tester, find.text('بطاقة'));
    await _tap(tester, _button(_markPaid));
    final due = (await _payment(500)).due.syp.toDecimalString();
    expect(due, isNot('0'));
    expect(find.textContaining('تسجيل دفعة '), findsOneWidget);
    expect(find.textContaining('(بطاقة)'), findsOneWidget);
    await _confirmDialog(tester);

    expect(find.text('فاتورة INV-202612-00500'), findsOneWidget);
    expect((await _payment(500)).status, PaymentStatus.paid);
    await _top(tester);
    // Nothing due any more: no "تسديد دين"; "دين" is still possible.
    expect(_button('تسديد دين'), findsNothing);
    expect(_button(_action), findsOneWidget);
  });

  testWidgets('admin turns a paid invoice into a debt with a reason', (
    tester,
  ) async {
    await _open(tester, 497);
    expect(_button(_markDebt), findsOneWidget);
    await tester.enterText(find.byType(AppTextField), 'شيك مرتجع');
    await _tap(tester, _button(_markDebt));
    expect(find.textContaining('إلغاء دفعات بقيمة'), findsOneWidget);
    await _confirmDialog(tester);
    expect((await _payment(497)).status, PaymentStatus.unpaid);
    await _top(tester);
    expect(_button('تسديد دين'), findsOneWidget);
  });

  testWidgets('a walk-in invoice: "دين" is disabled with the reason and '
      'nothing can be sent', (tester) async {
    await _open(tester, 502);
    expect(find.text(_noCustomer), findsOneWidget);
    expect(find.byType(SegmentedSwitch<PaymentStatusChange>), findsOneWidget);
    // Tapping the disabled "دين" changes nothing.
    await _tap(tester, find.text('دين').last);
    expect(find.text(_noCustomer), findsOneWidget);
    expect(find.byType(AppTextField), findsNothing);
    expect(_button(_markDebt), findsNothing);
    expect(_button(_markPaid), findsNothing);
    expect((await _payment(502)).status, PaymentStatus.paid);
  });

  testWidgets('a partly paid invoice offers both; switching changes the '
      'button', (tester) async {
    await _open(tester, 498);
    expect(_button(_markPaid), findsOneWidget);
    await _tap(tester, find.text('دين').last);
    expect(_button(_markDebt), findsOneWidget);
  });

  testWidgets('cancel at the confirm sends nothing', (tester) async {
    await _open(tester, 500);
    await _tap(tester, _button(_markPaid));
    await _tap(tester, find.text('إلغاء'));
    expect(find.byType(ConfirmDialog), findsNothing);
    expect((await _payment(500)).status, PaymentStatus.unpaid);
  });

  testWidgets("a 422 shows the server's message as is", (tester) async {
    await _open(tester, 500);
    _server.failure = const ApiError(
      ApiErrorType.validation,
      statusCode: 422,
      code: 'validation_failed',
      message: _alreadyPaid,
    );
    await _tap(tester, _button(_markPaid));
    await _confirmDialog(tester);
    expect(find.text(_alreadyPaid), findsOneWidget);
    expect(find.byType(PaymentStatusScreen), findsOneWidget);
  });

  testWidgets('a worker sees no "حالة الدفع"; a link to it goes home', (
    tester,
  ) async {
    await pumpInvoicesApp(tester, location: '/invoices/500', push: true);
    expect(find.text('فاتورة INV-202612-00500'), findsOneWidget);
    expect(_button(_action), findsNothing);
    appRouter(tester).go('/invoices/500/payment-status');
    await settle(tester);
    expect(find.byType(PaymentStatusScreen), findsNothing);
  });

  for (final id in const [496, 494]) {
    testWidgets('no "حالة الدفع" on $id (cancelled or replaced)', (
      tester,
    ) async {
      await pumpInvoicesApp(
        tester,
        token: adminToken,
        location: '/invoices/$id',
        push: true,
      );
      expect(find.text('فاتورة INV-202612-00$id'), findsOneWidget);
      expect(_button(_action), findsNothing);
    });
  }

  testWidgets('a link on a cancelled invoice says nothing can change', (
    tester,
  ) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/496/payment-status',
      push: true,
    );
    expect(
      find.text('لا يمكن تغيير حالة الدفع لهذه الفاتورة.'),
      findsOneWidget,
    );
  });
}
