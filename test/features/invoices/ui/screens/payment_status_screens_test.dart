import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle;
import '../../../../helpers/invoices_app.dart';

// Arabic copy the user sees (app_ar.arb).
const _action = 'تغيير حالة الدفع';
const _submit = 'حفظ حالة الدفع';
const _debt = 'دين';
const _markPaid = 'تأكيد الدفع';
const _makeDebt = 'تأكيد الدين';

Finder _button(String label) => find.widgetWithText(AppButton, label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _confirm(WidgetTester tester, String label) => _tap(
  tester,
  find.descendant(
    of: find.byType(ConfirmDialog),
    matching: find.widgetWithText(AppButton, label),
  ),
);

FakeSalesRepo get _server => sl<PaymentStatusRepo>() as FakeSalesRepo;

Future<void> _open(WidgetTester tester, {int id = 498}) async {
  await pumpInvoicesApp(
    tester,
    token: adminToken,
    location: '/invoices/$id',
    push: true,
  );
  await _tap(tester, _button(_action));
}

Future<PaymentStatus> _status(int id) async =>
    (await _server.invoice(id)).dataOrNull!.payment.status;

void main() {
  testWidgets('"مدفوعة": the confirm shows the exact due amount; back on '
      'the invoice it is paid', (tester) async {
    await _open(tester);
    expect(find.text('حالة الدفع'), findsWidgets);
    expect(find.text('1,755,000 ل.س'), findsWidgets);
    await _tap(tester, find.text('بطاقة'));
    await _tap(tester, _button(_submit));
    expect(find.text('تسجيل الفاتورة مدفوعة؟'), findsOneWidget);
    expect(
      find.text('يُسجَّل دفع 1,755,000 ل.س على الفاتورة INV-202612-00498.'),
      findsOneWidget,
    );
    await _confirm(tester, _markPaid);

    expect(find.text('فاتورة INV-202612-00498'), findsOneWidget);
    expect(await _status(498), PaymentStatus.paid);
    expect(_button('تسديد دين'), findsNothing);
  });

  testWidgets('"دين": the confirm shows the exact paid amount', (tester) async {
    await _open(tester);
    await _tap(tester, find.text(_debt).last);
    expect(find.text('585,000 ل.س'), findsWidgets);
    await _tap(tester, _button(_submit));
    expect(find.text('تحويل الفاتورة إلى دين؟'), findsOneWidget);
    expect(
      find.text(
        'يُلغى المدفوع 585,000 ل.س على الفاتورة INV-202612-00498 فتصبح '
        'ديناً كاملاً.',
      ),
      findsOneWidget,
    );
    await _confirm(tester, _makeDebt);
    expect(await _status(498), PaymentStatus.unpaid);
  });

  testWidgets('a paid invoice: "مدفوعة" says so and cannot be saved', (
    tester,
  ) async {
    await _open(tester, id: 502);
    await _tap(tester, find.text('مدفوعة').last);
    expect(find.text('الفاتورة مدفوعة بالكامل أصلاً.'), findsOneWidget);
    final save = tester.widget<AppButton>(_button(_submit));
    expect(save.onPressed, isNull);
  });

  testWidgets("a 422 shows the server's message; nothing changes", (
    tester,
  ) async {
    await _open(tester);
    _server.failure = const ApiError(
      ApiErrorType.validation,
      statusCode: 422,
      code: 'validation_failed',
      message: 'هذه الدفعة مشتركة مع فواتير أخرى.',
    );
    await _tap(tester, find.text(_debt).last);
    await _tap(tester, _button(_submit));
    await _confirm(tester, _makeDebt);
    expect(find.text('هذه الدفعة مشتركة مع فواتير أخرى.'), findsOneWidget);
    _server.failure = null;
    expect(await _status(498), PaymentStatus.partial);
  });

  testWidgets('cancel at the confirm sends nothing', (tester) async {
    await _open(tester);
    await _tap(tester, _button(_submit));
    await _tap(tester, find.text('إلغاء'));
    expect(find.byType(ConfirmDialog), findsNothing);
    expect(await _status(498), PaymentStatus.partial);
  });

  testWidgets('a worker sees no "تغيير حالة الدفع"; a link to it goes home', (
    tester,
  ) async {
    await pumpInvoicesApp(tester, location: '/invoices/498', push: true);
    expect(find.text('فاتورة INV-202612-00498'), findsOneWidget);
    expect(_button(_action), findsNothing);
    appRouter(tester).go('/invoices/498/payment-status');
    await settle(tester);
    expect(_button(_submit), findsNothing);
  });

  for (final id in [494, 496]) {
    testWidgets('no "تغيير حالة الدفع" on $id (replaced or cancelled)', (
      tester,
    ) async {
      await pumpInvoicesApp(
        tester,
        token: adminToken,
        location: '/invoices/$id',
        push: true,
      );
      expect(_button(_action), findsNothing);
    });
  }
}
