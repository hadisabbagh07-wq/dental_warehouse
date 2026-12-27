import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/return_line_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appLocation, appRouter, settle;
import '../../../../helpers/invoices_app.dart';
import '../../../../helpers/scan_fakes.dart';

// Arabic copy the user sees (app_ar.arb).
const _returnGoods = 'إرجاع مواد';
const _return = 'إرجاع';
const _reissue = 'إعادة إصدار الفاتورة';
const _pending = 'مرتجع بانتظار إعادة الإصدار';
const _covered = 'يُخصم المرتجع كاملاً من الدين';
const _name = 'كومبوزيت ضوئي فيلتك Z350 XT لون A3';

Finder _button(String label) => find.widgetWithText(AppButton, label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

/// Confirms the open dialog with its [label] button.
Future<void> _confirm(WidgetTester tester, String label) => _tap(
  tester,
  find.descendant(
    of: find.byType(ConfirmDialog),
    matching: find.widgetWithText(AppButton, label),
  ),
);

void main() {
  testWidgets('admin: tap an item, refund in USD, reissue, open the new one', (
    tester,
  ) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/498',
      push: true,
    );
    await _tap(tester, _button(_returnGoods));
    expect(find.text('إرجاع مواد'), findsWidgets);
    expect(find.text(_pending), findsNothing);
    expect(enabledButton(tester, _reissue), isNull);

    // All 4 back: more than the debt, so the settlement choices show.
    for (var n = 0; n < 3; n++) {
      await _tap(tester, find.byTooltip('زيادة الكمية'));
    }
    await _tap(tester, _button(_return));
    expect(find.byType(ConfirmDialog), findsOneWidget);
    await _confirm(tester, _return);
    expect(find.text(_pending), findsOneWidget);
    expect(find.text('أُرجعت كلها'), findsOneWidget);
    expect(find.text(_covered), findsNothing);

    await _tap(tester, find.text('إرجاع المبلغ'));
    expect(find.text('عملة الإرجاع'), findsOneWidget);
    await _tap(tester, find.text('دولار').last);
    await _tap(tester, _button(_reissue));
    await _confirm(tester, 'إعادة الإصدار');

    // The new invoice opens, with the settlement the server reports.
    expect(find.text('فاتورة INV-202612-00503'), findsOneWidget);
    expect(find.text('بدل الفاتورة INV-202612-00498'), findsOneWidget);
    expect(find.text('تسوية المرتجع RET-202612-00002'), findsOneWidget);
    expect(find.text('خُصم من الدين'), findsOneWidget);
    expect(find.text('أُعيد للزبون'), findsOneWidget);

    // Back on the old invoice: replaced, the balance moved, no return.
    appRouter(tester).pop();
    await settle(tester);
    await tester.fling(
      find.byType(Scrollable).last,
      const Offset(0, 2000),
      3000,
    );
    await settle(tester);
    expect(find.text('فاتورة INV-202612-00498'), findsOneWidget);
    expect(find.text('مستبدلة'), findsOneWidget);
    expect(find.text('استُبدلت بالفاتورة INV-202612-00503'), findsOneWidget);
    expect(_button(_returnGoods), findsNothing);
    expect(find.text('المتبقي'), findsNothing);
    await _tap(tester, find.text('انتقل الرصيد إلى الفاتورة INV-202612-00503'));
    expect(find.text('فاتورة INV-202612-00503'), findsOneWidget);
  });

  testWidgets('the confirm shows exactly the quantity that is sent', (
    tester,
  ) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/498',
      push: true,
    );
    await _tap(tester, _button(_returnGoods));
    // Starts at 1: a return is saved at once.
    expect(find.text('بيع 4 · يمكن إرجاع 4'), findsOneWidget);
    expect(find.bySemanticsLabel('الكمية 1'), findsOneWidget);
    await _tap(tester, find.byTooltip('زيادة الكمية'));
    await _tap(tester, _button(_return));
    expect(find.text('إرجاع 2 × $_name؟'), findsOneWidget);
    await _confirm(tester, _return);
    expect(find.text('2 × $_name'), findsOneWidget);
    expect(find.text('بيع 4 · يمكن إرجاع 2'), findsOneWidget);
    // 2 × 585,000 is less than the 1,755,000 debt: no choice to make.
    expect(find.text(_covered), findsOneWidget);
    expect(find.text('إرجاع المبلغ'), findsNothing);
  });

  testWidgets('leaving before the reissue: the invoice offers to continue', (
    tester,
  ) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/498',
      push: true,
    );
    await _tap(tester, _button(_returnGoods));
    await _tap(tester, _button(_return));
    await _confirm(tester, _return);
    appRouter(tester).pop();
    await settle(tester);
    expect(find.text('فاتورة INV-202612-00498'), findsOneWidget);
    expect(find.text(_pending), findsOneWidget);
    expect(_button(_returnGoods), findsNothing);
    await _tap(tester, _button('متابعة إعادة الإصدار'));
    expect(find.text(_pending), findsOneWidget);
    expect(_button(_reissue), findsOneWidget);
  });

  testWidgets('a worker sees no return; a link to it goes home', (
    tester,
  ) async {
    await pumpInvoicesApp(tester, location: '/invoices/498', push: true);
    expect(find.text('فاتورة INV-202612-00498'), findsOneWidget);
    expect(_button(_returnGoods), findsNothing);
    appRouter(tester).go('/invoices/498/return');
    await settle(tester);
    expect(appLocation(tester), '/');
  });

  testWidgets('a 403 on the tap names the action', (tester) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/498',
      push: true,
    );
    await _tap(tester, _button(_returnGoods));
    (sl<ReturnsRepo>() as FakeSalesRepo).failure = const ApiError(
      ApiErrorType.permission,
      statusCode: 403,
      code: 'forbidden',
    );
    await _tap(tester, _button(_return));
    await _confirm(tester, _return);
    expect(find.text('الإرجاع غير متاح لحسابك حالياً'), findsOneWidget);
    expect(find.text(_pending), findsNothing);
  });

  group('scan', () {
    Future<void> scan(WidgetTester tester, String code) async {
      await _tap(tester, _button('مسح الباركود بالكاميرا'));
      (sl<ScannerViewFactory>() as FakeScannerViewFactory).read(code);
      await settle(tester);
    }

    Future<void> open(WidgetTester tester) async {
      await pumpInvoicesApp(
        tester,
        token: adminToken,
        location: '/invoices/498',
        push: true,
      );
      await _tap(tester, _button(_returnGoods));
    }

    testWidgets('finds the line and returns nothing by itself', (tester) async {
      await open(tester);
      await scan(tester, '6291000000020');
      final line = tester.widget<ReturnLineWidget>(
        find.byType(ReturnLineWidget),
      );
      expect(line.found, isTrue);
      expect(find.text(_pending), findsNothing);
      expect(find.byType(ConfirmDialog), findsNothing);
      // Then the return as always.
      await _tap(tester, _button(_return));
      await _confirm(tester, _return);
      expect(find.text(_pending), findsOneWidget);
    });

    testWidgets('a product of another sale is named', (tester) async {
      await open(tester);
      await scan(tester, '6291000000013');
      expect(find.textContaining('ليس في هذه الفاتورة'), findsOneWidget);
      expect(
        tester.widget<ReturnLineWidget>(find.byType(ReturnLineWidget)).found,
        isFalse,
      );
    });

    testWidgets('unknown code: back to the lines; no photo button', (
      tester,
    ) async {
      await open(tester);
      await _tap(tester, _button('مسح الباركود بالكاميرا'));
      expect(find.text('لا يوجد رمز؟ صوّر المنتج'), findsNothing);
      (sl<ScannerViewFactory>() as FakeScannerViewFactory).read(
        '4006381333931',
      );
      await settle(tester);
      expect(find.text('لم نجد منتجاً بهذا الرمز'), findsOneWidget);
      await tester.tap(find.text('اختيار من مواد الفاتورة'));
      await settle(tester);
      expect(find.byType(ReturnLineWidget), findsOneWidget);
    });
  });

  testWidgets('cancelling the confirm sends nothing', (tester) async {
    await pumpInvoicesApp(
      tester,
      token: adminToken,
      location: '/invoices/498',
      push: true,
    );
    await _tap(tester, _button(_returnGoods));
    await _tap(tester, _button(_return));
    await _tap(tester, find.text('إلغاء'));
    expect(find.text(_pending), findsNothing);
    expect(find.text('بيع 4 · يمكن إرجاع 4'), findsOneWidget);
  });

  testWidgets('no return button on a replaced or cancelled invoice', (
    tester,
  ) async {
    await pumpInvoicesApp(tester, location: '/invoices/494', push: true);
    expect(_button(_returnGoods), findsNothing);
    appRouter(tester).go('/invoices/496');
    await settle(tester);
    expect(_button(_returnGoods), findsNothing);
  });
}

/// The [label] button's callback (null when disabled or missing).
VoidCallback? enabledButton(WidgetTester tester, String label) {
  final f = _button(label);
  return f.evaluate().isEmpty ? null : tester.widget<AppButton>(f).onPressed;
}
