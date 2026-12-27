import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/add_button.dart';
import 'package:dental_warehouse/core/components/bottom_pill_nav.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:dental_warehouse/features/home/ui/widgets/seller_sales_row_widget.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/widgets/cart_bar_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/auth_harness.dart';
import '../../../helpers/catalog_app.dart';
import '../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../helpers/daily_sales_fakes.dart';
import '../../../helpers/pump_component.dart';
import '../../../helpers/test_app.dart';

/// Scrolled to its end, a list shows its last item fully above what floats
/// over it, also on a phone with a tall system navigation bar.
void main() {
  /// Android's three-button bar.
  void useNavigationBar(WidgetTester tester, double height) {
    tester.view
      ..padding = FakeViewPadding(bottom: height)
      ..viewPadding = FakeViewPadding(bottom: height);
  }

  for (final bar in [0.0, 48.0]) {
    testWidgets('home: the last seller, system bar $bar', (tester) async {
      tester.usePhoneScreen();
      useNavigationBar(tester, bar);
      final app = testScope(
        auth: AuthHarness(token: adminToken),
        child: const App(),
      );
      sl.registerSingleton<DailySalesRepo>(
        ScriptedDailySalesRepo(Success(dailySalesExample(admin: true))),
      );
      await tester.pumpWidget(app);
      await settle(tester);
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.byType(SellerSalesRowWidget).last).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(BottomPillNav)).dy),
      );
    });

    testWidgets('catalog: the last product, system bar $bar', (tester) async {
      useNavigationBar(tester, bar);
      await pumpCatalogApp(tester, seed: fakeCatalog.take(6).toList());
      await tester.tap(find.byType(AddButton).first);
      await settle(tester);
      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.byType(ProductCard).last).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(CartBarWidget)).dy),
      );
    });
  }
}
