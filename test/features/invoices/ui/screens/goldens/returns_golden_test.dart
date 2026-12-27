@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle;
import '../../../../../helpers/invoices_app.dart';
import '../../../../../helpers/scan_fakes.dart';

/// Returns on the Laravel invoices: picking items and a return the debt
/// covers on 498 (4 sold, partly paid); the settlement (store credit /
/// refund + currency), the new invoice with the server's settlement and
/// the replaced one on 495 (paid); the worker's 403; a return left before
/// its reissue. These images are the PR screenshots.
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

  Future<void> confirm(WidgetTester tester, String label) => tap(
    tester,
    find.descendant(
      of: find.byType(ConfirmDialog),
      matching: find.widgetWithText(AppButton, label),
    ),
  );

  Future<void> scrollToEnd(WidgetTester tester) async {
    await tester.fling(
      find.byType(Scrollable).last,
      const Offset(0, -3000),
      3000,
    );
    await settle(tester);
  }

  /// Opens the return of [id] from its page: 498 (4 sold, 1,755,000 of
  /// debt) or 495 (2 sold, paid in full).
  Future<void> openReturn(
    WidgetTester tester, {
    int id = 498,
    String token = adminToken,
    bool dark = false,
  }) async {
    await pumpInvoicesApp(
      tester,
      token: token,
      dark: dark,
      location: '/invoices/$id',
      push: true,
    );
    await tap(tester, button('إرجاع مواد'));
  }

  /// Returns one of the four (less than the debt).
  Future<void> returnOne(WidgetTester tester) async {
    await tap(tester, button('إرجاع'));
    await confirm(tester, 'إرجاع');
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('picking items $theme', (tester) async {
      await openReturn(tester, dark: dark);
      await shoot(tester, 'return_pick_$theme');
    });
  }

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    testWidgets('the scan found its line $theme', (tester) async {
      await openReturn(tester, dark: dark);
      await tap(tester, button('مسح الباركود بالكاميرا'));
      (sl<ScannerViewFactory>() as FakeScannerViewFactory).read(
        '6291000000020',
      );
      await settle(tester);
      await shoot(tester, 'return_scan_found_$theme');
    });
  }

  testWidgets('the scanned product is not on this invoice', (tester) async {
    await openReturn(tester);
    await tap(tester, button('مسح الباركود بالكاميرا'));
    (sl<ScannerViewFactory>() as FakeScannerViewFactory).read('6291000000013');
    await settle(tester);
    await shoot(tester, 'return_scan_not_on_invoice');
  });

  testWidgets('scanning for a return, an unknown code', (tester) async {
    await openReturn(tester);
    await tap(tester, button('مسح الباركود بالكاميرا'));
    (sl<ScannerViewFactory>() as FakeScannerViewFactory).read('4006381333931');
    await settle(tester);
    await shoot(tester, 'return_scan_unknown');
  });

  testWidgets('confirming one line', (tester) async {
    await openReturn(tester);
    await tap(tester, find.byTooltip('زيادة الكمية'));
    await tap(tester, button('إرجاع'));
    await shoot(tester, 'return_confirm_light');
  });

  testWidgets('settlement: covered by the debt, no choice', (tester) async {
    await openReturn(tester);
    await returnOne(tester);
    await scrollToEnd(tester);
    await shoot(tester, 'return_settlement_covered_light');
  });

  testWidgets('settlement: store credit (a paid invoice)', (tester) async {
    await openReturn(tester, id: 495);
    await returnOne(tester);
    await scrollToEnd(tester);
    await shoot(tester, 'return_settlement_credit_light');
  });

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('settlement: refund in USD $theme', (tester) async {
      await openReturn(tester, id: 495, dark: dark);
      await returnOne(tester);
      await tap(tester, find.text('إرجاع المبلغ'));
      await tap(tester, find.text('دولار').last);
      await scrollToEnd(tester);
      await shoot(tester, 'return_settlement_refund_$theme');
    });
  }

  testWidgets('a 403 on the tap (if Laravel ever sends one)', (tester) async {
    await openReturn(tester);
    (sl<ReturnsRepo>() as FakeSalesRepo).failure = const ApiError(
      ApiErrorType.permission,
      statusCode: 403,
      code: 'forbidden',
    );
    await tap(tester, button('إرجاع'));
    await confirm(tester, 'إرجاع');
    await shoot(tester, 'return_forbidden_light');
  });

  Future<void> reissueWithRefund(WidgetTester tester) async {
    await openReturn(tester, id: 495);
    await returnOne(tester);
    await tap(tester, find.text('إرجاع المبلغ'));
    await tap(tester, find.text('دولار').last);
    await tap(tester, button('إعادة إصدار الفاتورة'));
    await confirm(tester, 'إعادة الإصدار');
  }

  testWidgets('reissue: the confirm', (tester) async {
    await openReturn(tester);
    await returnOne(tester);
    await tap(tester, button('إعادة إصدار الفاتورة'));
    await shoot(tester, 'return_reissue_confirm_light');
  });

  testWidgets('left before the reissue: continue it', (tester) async {
    await openReturn(tester);
    await returnOne(tester);
    appRouter(tester).pop();
    await settle(tester);
    await shoot(tester, 'invoice_details_pending_light');
  });

  testWidgets('the new invoice', (tester) async {
    await reissueWithRefund(tester);
    await shoot(tester, 'invoice_details_reissued_light');
    await scrollToEnd(tester);
    await shoot(tester, 'invoice_details_reissued_settlement_light');
  });

  testWidgets('the replaced invoice', (tester) async {
    await reissueWithRefund(tester);
    appRouter(tester).pop();
    await settle(tester);
    await tester.fling(
      find.byType(Scrollable).last,
      const Offset(0, 3000),
      3000,
    );
    await settle(tester);
    await shoot(tester, 'invoice_details_replaced_after_return_light');
    await scrollToEnd(tester);
    await shoot(tester, 'invoice_details_replaced_settlement_light');
  });
}
