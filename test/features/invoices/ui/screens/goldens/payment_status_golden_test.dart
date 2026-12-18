@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../../helpers/invoices_app.dart';

/// "حالة الدفع" (admin): a debt (500) marked paid, a partly paid invoice
/// (498) with both changes, a paid one (497) turned into a debt, a paid
/// walk-in (502) where "دين" is disabled, both
/// confirms with the exact server amount, the server's 422 message, and
/// the form at 1.3x text. These images are the PR screenshots.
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

  Future<void> open(
    WidgetTester tester,
    int id, {
    bool dark = false,
    double textScale = 1,
  }) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      dark: dark,
      textScale: textScale,
      location: '/invoices/$id',
      push: true,
    );
    await tap(tester, button('حالة الدفع'));
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('a debt, "مدفوعة" $theme', (tester) async {
      await open(tester, 500, dark: dark);
      await shoot(tester, 'payment_status_paid_$theme');
    });
  }

  testWidgets('"مدفوعة" confirm, in dollars by card', (tester) async {
    await open(tester, 500);
    await tap(tester, find.text('دولار').last);
    await tap(tester, find.text('بطاقة'));
    await tap(tester, button('تسجيل الفاتورة مدفوعة'));
    await shoot(tester, 'payment_status_paid_confirm_light');
  });

  testWidgets('partly paid: both changes', (tester) async {
    await open(tester, 498);
    await shoot(tester, 'payment_status_both_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('a paid invoice, "دين" with a reason $theme', (tester) async {
      await open(tester, 497, dark: dark);
      await tester.enterText(find.byType(AppTextField), 'شيك مرتجع');
      await shoot(tester, 'payment_status_unpaid_$theme');
    });
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('a walk-in invoice: "دين" disabled $theme', (tester) async {
      await open(tester, 502, dark: dark);
      await shoot(tester, 'payment_status_walk_in_$theme');
    });
  }

  testWidgets('"دين" confirm', (tester) async {
    await open(tester, 497);
    await tap(tester, button('تحويل الفاتورة إلى دين'));
    await shoot(tester, 'payment_status_unpaid_confirm_light');
  });

  testWidgets("the server's 422 message", (tester) async {
    await open(tester, 500);
    (sl<DebtsRepo>() as FakeSalesRepo).failure = const ApiError(
      ApiErrorType.validation,
      statusCode: 422,
      code: 'validation_failed',
      message: 'لا يمكن إلغاء دفعة مشتركة مع فواتير أخرى.',
    );
    await tap(tester, button('تسجيل الفاتورة مدفوعة'));
    await tap(tester, button('تأكيد'));
    await shoot(tester, 'payment_status_error_light');
  });

  testWidgets('the form at 1.3x text', (tester) async {
    await open(tester, 498, textScale: 1.3);
    await shoot(tester, 'payment_status_both_light_text130');
  });

  testWidgets('invoice details after "مدفوعة"', (tester) async {
    await open(tester, 500);
    await tap(tester, button('تسجيل الفاتورة مدفوعة'));
    await tap(tester, button('تأكيد'));
    await tester.fling(
      find.byType(Scrollable).last,
      const Offset(0, 3000),
      3000,
    );
    await shoot(tester, 'invoice_details_after_status_paid_light');
  });
}
