@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../../helpers/invoices_app.dart';

/// Payment status (admin) on 498 (585,000 paid, 1,755,000 due): "مدفوعة"
/// and "دين" with their confirm dialogs, a paid invoice (502), and the
/// server's 422. These images are the PR screenshots.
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

  Future<void> open(WidgetTester tester, {bool dark = false, int id = 498}) =>
      pumpInvoicesApp(
        tester,
        token: adminToken,
        dark: dark,
        location: '/invoices/$id/payment-status',
        push: true,
      );

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('"مدفوعة" $theme', (tester) async {
      await open(tester, dark: dark);
      await shoot(tester, 'payment_status_paid_$theme');
    });

    testWidgets('"دين" $theme', (tester) async {
      await open(tester, dark: dark);
      await tap(tester, find.text('دين').last);
      await shoot(tester, 'payment_status_debt_$theme');
    });
  }

  testWidgets('"مدفوعة" confirm', (tester) async {
    await open(tester);
    await tap(tester, find.text('بطاقة'));
    await tap(tester, button('حفظ حالة الدفع'));
    await shoot(tester, 'payment_status_paid_confirm_light');
  });

  testWidgets('"دين" confirm', (tester) async {
    await open(tester);
    await tap(tester, find.text('دين').last);
    await tap(tester, button('حفظ حالة الدفع'));
    await shoot(tester, 'payment_status_debt_confirm_light');
  });

  testWidgets('already paid', (tester) async {
    await open(tester, id: 502);
    await tap(tester, find.text('مدفوعة').last);
    await shoot(tester, 'payment_status_already_paid_light');
  });

  testWidgets("the server's 422", (tester) async {
    await open(tester);
    (sl<PaymentStatusRepo>() as FakeSalesRepo).failure = const ApiError(
      ApiErrorType.validation,
      statusCode: 422,
      code: 'validation_failed',
      message: 'هذه الدفعة مشتركة مع فواتير أخرى، يلغيها المدير العام فقط.',
    );
    await tap(tester, find.text('دين').last);
    await tap(tester, button('حفظ حالة الدفع'));
    await tap(tester, find.widgetWithText(AppButton, 'تأكيد الدين').last);
    await shoot(tester, 'payment_status_error_light');
  });
}
