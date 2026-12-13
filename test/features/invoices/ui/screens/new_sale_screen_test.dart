import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../helpers/sale_app.dart';
import '../../../../helpers/sale_drafts.dart';

const _a2 = 'كومبوزيت ضوئي فيلتك Z350 XT لون A2';
const _a3 = 'كومبوزيت ضوئي فيلتك Z350 XT لون A3';

void main() {
  AppButton saveButton(WidgetTester tester) =>
      tester.widget<AppButton>(find.widgetWithText(AppButton, 'حفظ وطباعة'));

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(EditableText).first, text);
    await settle(tester);
  }

  Future<void> closeRestoredBanner(WidgetTester tester) async {
    await tester.tap(find.byTooltip('إغلاق'));
    await settle(tester);
  }

  testWidgets('an empty sale says how to start; save is disabled', (
    tester,
  ) async {
    await pumpSaleApp(tester);
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
    expect(find.text('زبون نقدي'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('the camera button is live and opens the scanner', (
    tester,
  ) async {
    await pumpSaleApp(tester);
    expect(
      tester.widget<ScanButton>(find.byType(ScanButton)).onPressed,
      isNotNull,
    );
    expect(find.text('قريباً'), findsNothing);
    await tester.tap(find.byType(ScanButton));
    await settle(tester);
    expect(find.text('مسح الباركود'), findsOneWidget);
  });

  testWidgets('search, tap to add; the search clears; save is enabled', (
    tester,
  ) async {
    final app = await pumpSaleApp(tester);
    await search(tester, 'CMP-101');
    expect(find.textContaining('585,000', findRichText: true), findsWidgets);
    await tester.tap(find.text(_a2));
    await settle(tester);
    expect(find.text('المنتجات في الفاتورة'), findsOneWidget);
    expect(find.text(_a2), findsOneWidget);
    expect(saveButton(tester).onPressed, isNotNull);
    expect(app.drafts.read(workerId)!.lines.single.quantity, 1);
  });

  testWidgets('an out-of-stock product cannot be added', (tester) async {
    final app = await pumpSaleApp(tester);
    await search(tester, 'CMP-105');
    await tester.tap(find.text('غلاس أينومر فوجي II LC'));
    await settle(tester);
    expect(
      find.text('الفاتورة فارغة'),
      findsNothing,
      reason: 'still searching',
    );
    expect(app.drafts.read(workerId), isNull);
  });

  testWidgets('the stepper stops at the stock and says so', (tester) async {
    await pumpSaleApp(
      tester,
      draft: savedDraft(lines: [draftLine(2, quantity: 5)]),
    );
    await closeRestoredBanner(tester);
    expect(find.text('المتوفر 6 فقط'), findsNothing);
    await tester.tap(find.byTooltip('زيادة الكمية'));
    await settle(tester);
    expect(find.text('المتوفر 6 فقط'), findsOneWidget);
    final stepper = tester.widget<QuantityStepper>(
      find.byType(QuantityStepper),
    );
    expect(stepper.value, 6);
    expect(stepper.max, 6);
  });

  testWidgets('a typed price shows "سعر معدّل" and the original struck', (
    tester,
  ) async {
    final app = await pumpSaleApp(
      tester,
      draft: savedDraft(lines: [draftLine(1)]),
    );
    await closeRestoredBanner(tester);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).last, '560000');
    await tester.tap(find.text('اعتماد السعر'));
    await settle(tester);
    expect(find.text('سعر معدّل'), findsOneWidget);
    expect(find.textContaining('560,000', findRichText: true), findsWidgets);
    expect(
      app.drafts.read(workerId)!.lines.single.priceOverride,
      const Money.syp(560000),
    );

    // Back to the base price.
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await settle(tester);
    await tester.tap(find.text('إرجاع السعر الأصلي'));
    await settle(tester);
    expect(find.text('سعر معدّل'), findsNothing);
    expect(app.drafts.read(workerId)!.lines.single.priceOverride, isNull);
  });

  testWidgets('a bad price shows an error and keeps the editor open', (
    tester,
  ) async {
    await pumpSaleApp(tester, draft: savedDraft(lines: [draftLine(1)]));
    await closeRestoredBanner(tester);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await settle(tester);
    // Lira has no decimals: since the Phase 4a review the field drops the
    // point while typing, so "12.5" can no longer be entered.
    await tester.enterText(find.byType(EditableText).last, '12.5');
    await settle(tester);
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).last)
          .controller
          .text,
      '125',
    );
    await tester.enterText(find.byType(EditableText).last, '');
    await tester.tap(find.text('اعتماد السعر'));
    await settle(tester);
    expect(find.text('اعتماد السعر'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await settle(tester);
    expect(find.text('اعتماد السعر'), findsNothing);
  });

  testWidgets('the delete icon removes a line', (tester) async {
    final app = await pumpSaleApp(tester, draft: savedDraft());
    await closeRestoredBanner(tester);
    await tester.tap(find.byTooltip('حذف $_a2 من الفاتورة'));
    await settle(tester);
    expect(find.text(_a2), findsNothing);
    expect(app.drafts.read(workerId)!.lines, hasLength(2));
  });

  testWidgets('switching to dollars reprices and is kept', (tester) async {
    final app = await pumpSaleApp(tester, draft: savedDraft());
    await closeRestoredBanner(tester);
    await tester.tap(find.text('دولار'));
    await settle(tester);
    expect(find.text(r'$45.00'), findsWidgets);
    expect(app.drafts.read(workerId)!.currency, Currency.usd);
  });

  testWidgets('a restored draft: start new asks first, then empties', (
    tester,
  ) async {
    final app = await pumpSaleApp(tester, draft: savedDraft(customer: laila));
    expect(find.text('استعدنا الفاتورة غير المحفوظة'), findsOneWidget);
    expect(find.text('د. ليلى حداد'), findsOneWidget);

    await tester.tap(find.text('بدء فاتورة جديدة'));
    await settle(tester);
    await tester.tap(find.text('متابعة الفاتورة'));
    await settle(tester);
    expect(find.text(_a2), findsOneWidget, reason: 'kept');

    await tester.tap(find.text('بدء فاتورة جديدة'));
    await settle(tester);
    await tester.tap(find.text('حذف'));
    await settle(tester);
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
    expect(find.text('زبون نقدي'), findsOneWidget);
    expect(app.drafts.read(workerId), isNull);
  });

  testWidgets('each user has their own draft', (tester) async {
    await pumpSaleApp(tester, token: adminToken, draft: savedDraft());
    expect(find.text('استعدنا الفاتورة غير المحفوظة'), findsOneWidget);
  });

  testWidgets('no rate: an error with retry, which recovers', (tester) async {
    final app = await pumpSaleApp(
      tester,
      setup: (app) => app.rate.failure = const ApiError(
        ApiErrorType.server,
        statusCode: 500,
      ),
    );
    expect(find.text('تعذّر جلب سعر الصرف'), findsOneWidget);
    app.rate.failure = null;
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
  });

  testWidgets('offline with a saved rate shows the offline banner', (
    tester,
  ) async {
    await pumpSaleApp(
      tester,
      setup: (app) => app.rate.cachedAt = DateTime.utc(2026, 12, 8),
    );
    expect(find.textContaining('بآخر سعر صرف محفوظ'), findsOneWidget);
  });

  testWidgets('a failed search can be retried', (tester) async {
    final app = await pumpSaleApp(
      tester,
      setup: (app) =>
          app.products.failure = const ApiError(ApiErrorType.server),
    );
    await search(tester, 'CMP-101');
    expect(find.text('تعذّر البحث عن المنتجات'), findsOneWidget);
    app.products.failure = null;
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.text(_a2), findsOneWidget);
    expect(find.text(_a3), findsNothing);
  });

  testWidgets('no overflow at 1.3x text with lines', (tester) async {
    await pumpSaleApp(tester, textScale: 1.3, draft: savedDraft());
    await closeRestoredBanner(tester);
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
