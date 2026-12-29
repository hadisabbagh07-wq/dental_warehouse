import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_line_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../helpers/max_discount.dart';
import '../../../../helpers/missing_prices.dart';
import '../../../../helpers/sale_app.dart';

const _a2 = 'كومبوزيت ضوئي فيلتك Z350 XT لون A2';

void main() {
  Finder saveButton() => find.widgetWithText(AppButton, 'حفظ وطباعة');

  SaleDraftReady sale(WidgetTester tester) =>
      saleCubit(tester).state as SaleDraftReady;

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(EditableText).first, text);
    await settle(tester);
  }

  testWidgets('an empty draft says how to start; nothing to save yet', (
    tester,
  ) async {
    final app = await pumpSaleApp(tester);
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
    expect(find.text('زبون نقدي'), findsOneWidget);
    expect(saveButton(), findsNothing);
    // Only the draft id is kept on the device.
    expect(app.drafts.read(workerId.value), sale(tester).invoice.id);
  });

  testWidgets('the camera button opens the scanner', (tester) async {
    await pumpSaleApp(tester);
    await tester.tap(find.byType(ScanButton));
    await settle(tester);
    expect(find.text('مسح الباركود'), findsOneWidget);
  });

  testWidgets('search, tap to add: the line and total come from the server', (
    tester,
  ) async {
    await pumpSaleApp(tester);
    await search(tester, 'CMP-101');
    await tester.tap(find.text(_a2));
    await settle(tester);
    expect(find.text('الفاتورة فارغة'), findsNothing);
    expect(sale(tester).invoice.items.single.productId, 1);
    // Walk-in: the first price, 45 USD = 5,990 SYP, from the server.
    expect(
      find.textContaining('5,990', findRichText: true),
      findsAtLeastNWidgets(2),
    );
    expect(saveButton(), findsOneWidget);
  });

  testWidgets('the stepper changes the quantity on the server', (tester) async {
    await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, 1)]);
    await tester.tap(find.byTooltip('زيادة الكمية').first);
    await settle(tester);
    expect(sale(tester).invoice.items.single.quantity, 2);
  });

  testWidgets('delete removes the line', (tester) async {
    await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, 1)]);
    await tester.tap(find.byTooltip('حذف $_a2 من الفاتورة'));
    await settle(tester);
    expect(sale(tester).invoice.items, isEmpty);
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
  });

  Finder switches() => find.byType(SegmentedSwitch<PriceTier>);

  group('the price of a line', () {
    testWidgets('each line has its own switch, named by its category; '
        'switching one leaves the other', (tester) async {
      await pumpSaleApp(tester);
      await seedSale(tester, items: [(1, 1), (61, 1)], customer: 3);
      expect(switches(), findsNWidgets(2));
      for (final name in ['طبيب', 'طالب', 'صيدلي', 'عموم']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('السعر الأول'), findsNothing);
      expect(find.text('السعر الثاني'), findsNothing);
      expect(sale(tester).invoice.items.map((i) => i.priceTier).toSet(), {
        PriceTier.first,
      });
      await tester.tap(find.text('طالب'));
      await settle(tester);
      expect(sale(tester).invoice.items.map((i) => i.priceTier), [
        PriceTier.second,
        PriceTier.first,
      ]);
      expect(
        find.textContaining('5,320', findRichText: true),
        findsAtLeastNWidgets(1),
      );
    });

    testWidgets('an empty sale has no switch', (tester) async {
      await pumpSaleApp(tester);
      expect(switches(), findsNothing);
    });

    testWidgets('offline the switches are disabled', (tester) async {
      final app = await pumpSaleApp(tester);
      await seedSale(tester, items: [(1, 1)]);
      app.sales.offline = true;
      await tester.tap(find.byTooltip('زيادة الكمية').first);
      await settle(tester);
      expect(
        tester.widget<SegmentedSwitch<PriceTier>>(switches()).onChanged,
        isNull,
      );
    });

    testWidgets('search asks for the first price, where a new line starts', (
      tester,
    ) async {
      final app = await pumpSaleApp(tester, cachedIds: {});
      await seedSale(tester, items: [(2, 1)]);
      await tester.tap(find.text('طالب'));
      await settle(tester);
      await search(tester, 'CMP-101');
      expect(app.lookup.searchTiers.last, PriceTier.first);
      expect(find.text('سعر 1'), findsNothing);
    });
  });

  testWidgets('a worker sees the unit price but cannot change it', (
    tester,
  ) async {
    await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, 1)]);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.text('اعتماد السعر'), findsNothing);
  });

  testWidgets('a 403 on a price edit shows the price message', (tester) async {
    final app = await pumpSaleApp(tester, token: adminToken);
    await seedSale(tester, items: [(1, 1)]);
    app.sales.failure = const ApiError(
      ApiErrorType.permission,
      statusCode: 403,
      code: 'forbidden',
    );
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).last, '5,000');
    await tester.tap(find.text('اعتماد السعر'));
    await settle(tester);
    expect(find.text('تعديل السعر غير متاح لحسابك حالياً'), findsOneWidget);
    expect(
      sale(tester).invoice.items.single.adjustedUnitPrice.syp,
      MoneyValue.parse(5990, Currency.syp),
    );
  });

  testWidgets(
    'an admin price edit shows the server price (no list price sent)',
    (tester) async {
      await pumpSaleApp(tester, token: adminToken);
      await seedSale(tester, items: [(1, 1)]);
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).last, '6,000');
      await tester.tap(find.text('اعتماد السعر'));
      await settle(tester);
      expect(
        sale(tester).invoice.items.single.adjustedUnitPrice.syp,
        MoneyValue.parse(6000, Currency.syp),
      );
      // The server sends no list price to admins, so the line is not marked
      // "سعر معدّل".
      expect(find.text('سعر معدّل'), findsNothing);
    },
  );

  Future<void> typePrice(WidgetTester tester, String price) async {
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).last, price);
    await tester.tap(find.text('اعتماد السعر'));
    await settle(tester);
  }

  testWidgets('more than 25% below the list price asks first: "تعديل" keeps '
      'the field and sends nothing', (tester) async {
    await pumpSaleApp(tester, token: adminToken);
    await seedSale(tester, items: [(1, 1)]);
    // "طبيب" list price 5,990; 4,000 is 33.2% below.
    await typePrice(tester, '4,000');
    expect(find.text('خصم كبير'), findsOneWidget);
    expect(find.text('السعر الجديد أقل من سعر الطبيب بـ 33%.'), findsOneWidget);
    await tester.tap(find.text('تعديل'));
    await settle(tester);
    expect(find.text('خصم كبير'), findsNothing);
    expect(find.text('اعتماد السعر'), findsOneWidget);
    expect(
      sale(tester).invoice.items.single.adjustedUnitPrice.syp,
      MoneyValue.parse(5990, Currency.syp),
    );
  });

  testWidgets('"تأكيد السعر" sends the price; the warning never blocks', (
    tester,
  ) async {
    await pumpSaleApp(tester, token: adminToken);
    await seedSale(tester, items: [(1, 1)]);
    await typePrice(tester, '4,000');
    await tester.tap(find.text('تأكيد السعر'));
    await settle(tester);
    expect(find.text('اعتماد السعر'), findsNothing);
    expect(
      sale(tester).invoice.items.single.adjustedUnitPrice.syp,
      MoneyValue.parse(4000, Currency.syp),
    );
  });

  testWidgets('25% or less below: no warning', (tester) async {
    await pumpSaleApp(tester, token: adminToken);
    await seedSale(tester, items: [(1, 1)]);
    await typePrice(tester, '4,493');
    expect(find.text('خصم كبير'), findsNothing);
    expect(
      sale(tester).invoice.items.single.adjustedUnitPrice.syp,
      MoneyValue.parse(4493, Currency.syp),
    );
  });

  group("the product's own maximum discount", () {
    Future<SaleApp> open(WidgetTester tester) async {
      final app = await pumpSaleApp(
        tester,
        token: adminToken,
        extraProducts: [maxDiscountProduct],
      );
      await saleCubit(tester).addProduct(maxDiscountProduct.id);
      await settle(tester);
      return app;
    }

    MoneyValue price(WidgetTester tester) =>
        sale(tester).invoice.items.single.adjustedUnitPrice.syp;

    testWidgets('below it: the lowest price and only "تعديل"; nothing is '
        'sent', (tester) async {
      await open(tester);
      await typePrice(tester, '5,389');
      expect(find.text('السعر أقل من المسموح'), findsOneWidget);
      expect(
        find.text('أقصى خصم على سعر الطبيب هو 10%، وأقل سعر مسموح 5,390 ل.س.'),
        findsOneWidget,
      );
      expect(find.text('تأكيد السعر'), findsNothing);
      await tester.tap(find.text('تعديل'));
      await settle(tester);
      expect(find.text('اعتماد السعر'), findsOneWidget);
      expect(price(tester), MoneyValue.parse(5990, Currency.syp));
    });

    testWidgets('exactly the lowest price is sent at once', (tester) async {
      await open(tester);
      await typePrice(tester, '5,390');
      expect(find.text('السعر أقل من المسموح'), findsNothing);
      expect(price(tester), MoneyValue.parse(5390, Currency.syp));
    });

    testWidgets('the product cannot be read: the server refuses and its '
        'message shows', (tester) async {
      final app = await open(tester);
      app.lookup.failure = const ApiError(ApiErrorType.network);
      await typePrice(tester, '5,000');
      expect(find.textContaining('أقل سعر مسموح للمنتج'), findsOneWidget);
      expect(price(tester), MoneyValue.parse(5990, Currency.syp));
    });
  });

  testWidgets('no list price readable (offline catalog): no warning', (
    tester,
  ) async {
    final app = await pumpSaleApp(tester, token: adminToken);
    await seedSale(tester, items: [(1, 1)]);
    app.lookup.failure = const ApiError(ApiErrorType.network);
    await typePrice(tester, '4,000');
    expect(find.text('خصم كبير'), findsNothing);
    expect(
      sale(tester).invoice.items.single.adjustedUnitPrice.syp,
      MoneyValue.parse(4000, Currency.syp),
    );
  });

  testWidgets('search: a product the device has not cached shows its one '
      'price under the name the server sent', (tester) async {
    final app = await pumpSaleApp(tester, cachedIds: {});
    await tester.enterText(find.byType(EditableText).first, 'CMP-101');
    await settle(tester);
    expect(app.lookup.searches, ['CMP-101']);
    expect(app.lookup.queries, isEmpty);
    expect(find.text('طبيب'), findsOneWidget);
    expect(find.text('سعر 1'), findsNothing);
  });

  testWidgets('search offline: the cached catalog answers, with the banner', (
    tester,
  ) async {
    final app = await pumpSaleApp(tester);
    app.lookup.cachedAt = DateTime.utc(2026, 12, 8);
    await tester.enterText(find.byType(EditableText).first, 'CMP-101');
    await settle(tester);
    expect(find.text('طبيب'), findsOneWidget);
    expect(find.textContaining('اتصال'), findsWidgets);
  });

  testWidgets('more than the stock: the server message, nothing added', (
    tester,
  ) async {
    await pumpSaleApp(tester);
    await saleCubit(tester).addProduct(2, quantity: 50);
    await settle(tester);
    expect(find.text('الكمية أكثر من المتوفر الآن'), findsOneWidget);
    expect(sale(tester).invoice.items, isEmpty);
  });

  testWidgets('nothing left: the line says "نفدت الكمية" and "+" is off', (
    tester,
  ) async {
    final app = await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, app.sales.stockOf(1))]);
    app.lookup.soldOut.add(1);
    await tester.tap(find.byTooltip('زيادة الكمية'));
    await settle(tester);
    expect(
      find.descendant(
        of: find.byType(SaleLineWidget),
        matching: find.text('نفدت الكمية'),
      ),
      findsOneWidget,
    );
    expect(find.text('الكمية أكثر من المتوفر الآن'), findsNothing);
    final stepper = tester.widget<QuantityStepper>(
      find.byType(QuantityStepper),
    );
    expect(stepper.max, stepper.value);
    await tester.tap(find.byTooltip('إنقاص الكمية'));
    await settle(tester);
    expect(find.text('نفدت الكمية'), findsNothing);
  });

  testWidgets('offline: read-only until retry reaches the server', (
    tester,
  ) async {
    final app = await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, 1)]);
    app.sales.offline = true;
    await tester.tap(find.byTooltip('زيادة الكمية').first);
    await settle(tester);
    expect(
      find.text('لا يوجد اتصال. الفاتورة للعرض فقط حتى يعود الاتصال.'),
      findsOneWidget,
    );
    expect(
      tester.widget<QuantityStepper>(find.byType(QuantityStepper)).onChanged,
      isNull,
    );
    expect(tester.widget<AppButton>(saveButton()).onPressed, isNull);

    app.sales.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(sale(tester).offline, isFalse);
    expect(tester.widget<AppButton>(saveButton()).onPressed, isNotNull);
  });

  testWidgets('opening offline: the offline state, retry opens the draft', (
    tester,
  ) async {
    final app = await pumpSaleApp(
      tester,
      setup: (app) => app.sales.offline = true,
    );
    expect(saleCubit(tester).state, isA<SaleDraftFailure>());
    app.sales.offline = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
  });

  testWidgets('a restart reopens the same draft', (tester) async {
    final app = await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, 1)]);
    final id = sale(tester).invoice.id;
    expect(app.drafts.read(workerId.value), id);
    await saleCubit(tester).start();
    await settle(tester);
    expect(sale(tester).invoice.id, id);
    expect(find.text(_a2), findsOneWidget);
  });

  testWidgets('a worker cancels their own draft, with a reason', (
    tester,
  ) async {
    final app = await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, 1)]);
    final old = sale(tester).invoice.id;
    await tester.tap(find.byTooltip('فاتورة جديدة'));
    await settle(tester);
    expect(find.text('سبب الإلغاء (اختياري)'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).last, ' الزبون ما بدو ');
    await tester.tap(find.text('إلغاء الفاتورة'));
    await settle(tester);
    expect(app.sales.cancelReasons, {old: 'الزبون ما بدو'});
    expect(sale(tester).invoice.id, isNot(old));
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
  });

  testWidgets('"متابعة الفاتورة" cancels nothing', (tester) async {
    final app = await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, 1)]);
    await tester.tap(find.byTooltip('فاتورة جديدة'));
    await settle(tester);
    await tester.tap(find.text('متابعة الفاتورة'));
    await settle(tester);
    expect(app.sales.cancelReasons, isEmpty);
    expect(find.text(_a2), findsOneWidget);
  });

  group('expiry', () {
    testWidgets('the header shows when the draft expires, in local time', (
      tester,
    ) async {
      await pumpSaleApp(tester);
      final at = sale(tester).invoice.expiresAt!.toLocal();
      String two(int n) => '$n'.padLeft(2, '0');
      expect(
        find.text('تنتهي ${two(at.hour)}:${two(at.minute)}'),
        findsOneWidget,
      );
    });

    testWidgets('an expired draft: the message, and a new one on tap only', (
      tester,
    ) async {
      final app = await pumpSaleApp(tester);
      await seedSale(tester, items: [(1, 1)]);
      final old = sale(tester).invoice.id;
      // The server drops it, as after 120 minutes.
      await app.sales.cancel(old);
      await tester.tap(find.byTooltip('زيادة الكمية').first);
      await settle(tester);
      expect(find.text('انتهت صلاحية هذه الفاتورة'), findsOneWidget);
      expect(find.byTooltip('فاتورة جديدة'), findsNothing);
      expect(app.drafts.read(workerId.value), isNull);
      await tester.tap(find.widgetWithText(AppButton, 'فاتورة جديدة'));
      await settle(tester);
      expect(sale(tester).invoice.id, isNot(old));
      expect(find.text('الفاتورة فارغة'), findsOneWidget);
    });
  });

  testWidgets('new invoice asks first; a 403 shows the cancel message', (
    tester,
  ) async {
    final app = await pumpSaleApp(tester, token: adminToken);
    await seedSale(tester, items: [(1, 1)]);
    app.sales.failure = const ApiError(
      ApiErrorType.permission,
      statusCode: 403,
      code: 'forbidden',
    );
    await tester.tap(find.byTooltip('فاتورة جديدة'));
    await settle(tester);
    expect(find.text('إلغاء هذه الفاتورة؟'), findsOneWidget);
    await tester.tap(find.text('إلغاء الفاتورة'));
    await settle(tester);
    expect(find.text('إلغاء الفاتورة غير متاح لحسابك حالياً'), findsOneWidget);
    expect(find.text(_a2), findsOneWidget);
  });

  testWidgets('an admin starts a new invoice', (tester) async {
    await pumpSaleApp(tester, token: adminToken);
    await seedSale(tester, items: [(1, 1)]);
    final old = sale(tester).invoice.id;
    await tester.tap(find.byTooltip('فاتورة جديدة'));
    await settle(tester);
    await tester.tap(find.text('إلغاء الفاتورة'));
    await settle(tester);
    expect(sale(tester).invoice.id, isNot(old));
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
  });

  testWidgets('the shown currency switches every amount', (tester) async {
    await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, 1)]);
    await tester.tap(find.text('دولار'));
    await settle(tester);
    expect(find.textContaining(r'$45.00', findRichText: true), findsWidgets);
  });

  group('prices not set yet', () {
    testWidgets('a missing price is named and cannot be chosen', (
      tester,
    ) async {
      await pumpSaleApp(tester, extraProducts: missingPriceProducts);
      await saleCubit(tester).addProduct(secondMissing.id);
      await settle(tester);
      expect(find.text('طالب: غير محدد'), findsOneWidget);
      await tester.tap(find.text('طالب: غير محدد'), warnIfMissed: false);
      await settle(tester);
      expect(sale(tester).invoice.items.single.priceTier, PriceTier.first);
    });

    testWidgets('search: a line starts on the second price when the first is '
        'missing; no price, no adding', (tester) async {
      await pumpSaleApp(tester, extraProducts: missingPriceProducts);
      await search(tester, bothMissing.name);
      await tester.tap(find.text(bothMissing.name).last, warnIfMissed: false);
      await settle(tester);
      expect(
        saleCubit(tester).state,
        isNot(
          isA<SaleDraftReady>().having(
            (s) => s.invoice.items,
            'items',
            isNotEmpty,
          ),
        ),
      );
      await search(tester, firstMissing.name);
      await tester.tap(find.text(firstMissing.name).last);
      await settle(tester);
      expect(sale(tester).invoice.items.single.priceTier, PriceTier.second);
      expect(find.text('طبيب: غير محدد'), findsOneWidget);
    });

    testWidgets('the server refuses: its message shows', (tester) async {
      await pumpSaleApp(tester, extraProducts: missingPriceProducts);
      await saleCubit(tester).addProduct(bothMissing.id);
      await settle(tester);
      expect(find.textContaining('بلا سعر محدد هنا'), findsOneWidget);
      expect(
        saleCubit(tester).state,
        isNot(
          isA<SaleDraftReady>().having(
            (s) => s.invoice.items,
            'items',
            isNotEmpty,
          ),
        ),
      );
    });
  });
}
