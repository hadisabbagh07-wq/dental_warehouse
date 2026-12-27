import 'package:dental_warehouse/core/components/add_button.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/new_sale_screen.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/screens/products_screen.dart';
import 'package:dental_warehouse/features/products/ui/widgets/cart_bar_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart' show settle;
import '../../../../helpers/missing_prices.dart';
import '../../../../helpers/pump_component.dart';

const _a2 = 'كومبوزيت ضوئي فيلتك Z350 XT لون A2';

Finder _card(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(ProductCard));

Finder _in(Finder card, Finder what) =>
    find.descendant(of: card, matching: what);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  final add = _in(_card(_a2), find.byType(AddButton));
  final more = _in(_card(_a2), find.byTooltip('زيادة الكمية'));
  final less = _in(_card(_a2), find.byTooltip('إنقاص الكمية'));

  FakeSalesRepo server() => sl<SaleDraftRepo>() as FakeSalesRepo;

  testWidgets('"+" adds to the invoice and stays on the catalog', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    expect(find.byType(CartBarWidget), findsNothing);
    await _tap(tester, add);
    expect(find.byType(ProductsScreen), findsOneWidget);
    expect(find.text('أُضيف: $_a2'), findsOneWidget);
    expect(add, findsNothing);
    expect(_in(_card(_a2), find.byType(QuantityStepper)), findsOneWidget);
    expect(find.text('الفاتورة: منتج واحد'), findsOneWidget);
    expect(
      _in(find.byType(CartBarWidget), find.text('5,990 ل.س')),
      findsOneWidget,
    );
    await tester.expectAccessible();
  });

  testWidgets('the stepper changes the quantity; "−" at 1 removes', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await _tap(tester, add);
    await _tap(tester, more);
    expect(
      _in(find.byType(CartBarWidget), find.text('11,980 ل.س')),
      findsOneWidget,
    );
    await _tap(tester, less);
    await _tap(tester, less);
    expect(add, findsOneWidget);
    expect(find.byType(CartBarWidget), findsNothing);
  });

  testWidgets('the bar opens the sale with the same invoice', (tester) async {
    await pumpCatalogApp(tester);
    await _tap(tester, add);
    await _tap(tester, find.text('عرض الفاتورة'));
    expect(find.byType(NewSaleScreen), findsOneWidget);
    expect(find.text(_a2), findsWidgets);
    // The "added" message still covers the stepper: scroll it clear.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -80));
    await settle(tester);
    await _tap(tester, find.byTooltip('زيادة الكمية').first);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(_in(_card(_a2), find.text('2')), findsOneWidget);
  });

  testWidgets('a refusal shows the reason and the server quantity', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    await tester.enterText(find.byType(TextField).first, 'CMP-102');
    await settle(tester);
    final card = _card('كومبوزيت ضوئي فيلتك Z350 XT لون A3');
    await _tap(tester, _in(card, find.byType(AddButton)));
    for (var i = 0; i < 6; i++) {
      await _tap(tester, _in(card, find.byTooltip('زيادة الكمية')));
    }
    expect(_in(card, find.text('6')), findsOneWidget);
    expect(find.textContaining('أُضيف'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('sold out since the list was read: "نفدت الكمية", the card and '
      '"+" show it', (tester) async {
    final catalog = await pumpCatalogApp(tester);
    await _tap(tester, add);
    await sl<SaleDraftCubit>().addProduct(1, quantity: server().stockOf(1));
    await settle(tester);
    catalog.soldOut.add(1);
    await _tap(tester, more);
    expect(find.text('نفدت الكمية'), findsOneWidget, reason: 'the message');
    expect(_in(_card(_a2), find.text('نفد من المخزون')), findsOneWidget);
    final stepper = tester.widget<QuantityStepper>(
      _in(_card(_a2), find.byType(QuantityStepper)),
    );
    expect(stepper.max, stepper.value);
  });

  testWidgets('a product with no stock: the grey "+" says why, every time', (
    tester,
  ) async {
    final out = fakeCatalog.firstWhere((p) => p.stockQuantity == 0);
    await pumpCatalogApp(tester, seed: [out]);
    for (var i = 0; i < 2; i++) {
      await _tap(tester, find.byType(AddButton));
      expect(find.text('نفدت الكمية'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      expect(find.text('نفدت الكمية'), findsNothing);
    }
    expect(find.byType(CartBarWidget), findsNothing);
    await tester.expectAccessible();
  });

  testWidgets('offline: "+" is disabled until the draft is read again', (
    tester,
  ) async {
    await pumpCatalogApp(tester);
    server().offline = true;
    await _tap(tester, add);
    expect(tester.widget<AddButton>(add).onPressed, isNull);
    expect(find.textContaining('للعرض فقط'), findsOneWidget);
    server().offline = false;
    await _tap(tester, find.text('إعادة المحاولة'));
    expect(tester.widget<AddButton>(add).onPressed, isNotNull);
    expect(find.textContaining('للعرض فقط'), findsNothing);
  });

  testWidgets('a list from the device cache cannot be sold from', (
    tester,
  ) async {
    await pumpCatalogApp(
      tester,
      setup: (repo) => repo.cachedAt = DateTime.utc(2026, 12, 9, 10),
    );
    expect(tester.widget<AddButton>(add).onPressed, isNull);
  });

  testWidgets('no overflow at 1.3 text scale with the bar and a stepper', (
    tester,
  ) async {
    await pumpCatalogApp(tester, textScale: 1.3);
    await _tap(tester, add);
    expect(find.byType(CartBarWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a product with no price at all cannot be added; one with a '
      'single price can', (tester) async {
    await pumpCatalogApp(tester, seed: [bothMissing, firstMissing]);
    final none = _card(bothMissing.name);
    expect(_in(none, find.text('غير محدد')), findsNWidgets(2));
    final button = _in(none, find.byType(AddButton));
    expect(tester.widget<AddButton>(button).onPressed, isNull);

    final second = _card(firstMissing.name);
    expect(_in(second, find.text('غير محدد')), findsOneWidget);
    final add = _in(second, find.byType(AddButton));
    expect(tester.widget<AddButton>(add).onPressed, isNotNull);
  });
}
