import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/new_sale_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/open_sale_choice_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle, workerToken;
import '../../../../helpers/open_sale.dart';
import '../../../../helpers/sale_app.dart';

const _a2 = 'كومبوزيت ضوئي فيلتك Z350 XT لون A2';

void main() {
  final choice = find.byType(OpenSaleChoiceWidget);
  final resume = find.widgetWithText(AppButton, 'متابعة الفاتورة المفتوحة');
  final cancel = find.widgetWithText(AppButton, 'إلغاؤها');

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  for (final (role, token) in [
    ('worker', workerToken),
    ('admin', adminToken),
  ]) {
    testWidgets('$role: an unfinished sale is offered first; continuing '
        'opens it', (tester) async {
      late final int id;
      await pumpSaleApp(
        tester,
        token: token,
        signedIn: (app) async => id = await leaveSaleOpen(app.sales),
      );
      expect(choice, findsOneWidget);
      expect(find.text('د. ليلى حداد'), findsOneWidget);
      expect(find.text(_a2), findsNothing);
      expect(find.byTooltip('فاتورة جديدة'), findsNothing);
      expect(find.widgetWithText(AppButton, 'حفظ وطباعة'), findsNothing);

      await tap(tester, resume);
      expect(choice, findsNothing);
      expect(find.text(_a2), findsOneWidget);
      expect(saleCubit(tester).state, isReadyWith(id));
    });
  }

  testWidgets('cancelling asks first, then an empty sale opens', (
    tester,
  ) async {
    late final int id;
    final app = await pumpSaleApp(
      tester,
      signedIn: (app) async => id = await leaveSaleOpen(app.sales),
    );
    await tap(tester, cancel);
    expect(app.sales.cancelReasons, isEmpty);
    await tap(tester, find.text('متابعة الفاتورة'));
    expect(choice, findsOneWidget, reason: 'nothing was cancelled');

    await tap(tester, cancel);
    await tap(tester, find.text('إلغاء الفاتورة'));
    expect(app.sales.cancelReasons.keys, [id]);
    expect(choice, findsNothing);
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
    // The first product of the new sale does not bring the question back.
    await seedSale(tester, items: [(1, 1)]);
    expect(choice, findsNothing);
    expect(find.text(_a2), findsOneWidget);
  });

  testWidgets('a refused cancel says why and keeps both choices', (
    tester,
  ) async {
    final app = await pumpSaleApp(
      tester,
      signedIn: (app) async => await leaveSaleOpen(app.sales),
    );
    app.sales.failure = const ApiError(
      ApiErrorType.permission,
      statusCode: 403,
      code: 'forbidden',
    );
    await tap(tester, cancel);
    await tap(tester, find.text('إلغاء الفاتورة'));
    expect(find.text('إلغاء الفاتورة غير متاح لحسابك حالياً'), findsOneWidget);
    expect(resume, findsOneWidget);
    expect(cancel, findsOneWidget);
  });

  testWidgets('leaving the sale and coming back offers it again', (
    tester,
  ) async {
    await pumpSaleApp(tester);
    expect(choice, findsNothing);
    await seedSale(tester, items: [(1, 1)]);
    expect(choice, findsNothing);
    appRouter(tester).pop();
    await settle(tester);
    appRouter(tester).push<Object?>('/invoices/new').ignore();
    await settle(tester);
    expect(find.byType(NewSaleScreen), findsOneWidget);
    expect(choice, findsOneWidget);
  });

  testWidgets('an open sale without products is not worth asking about', (
    tester,
  ) async {
    await pumpSaleApp(
      tester,
      signedIn: (app) async =>
          await leaveSaleOpen(app.sales, products: const []),
    );
    expect(choice, findsNothing);
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
  });

  testWidgets('offline: it can be looked at, not cancelled', (tester) async {
    final app = await pumpSaleApp(tester);
    await seedSale(tester, items: [(1, 1)]);
    appRouter(tester).pop();
    await settle(tester);
    app.sales.offline = true;
    appRouter(tester).push<Object?>('/invoices/new').ignore();
    await settle(tester);
    expect(tester.widget<AppButton>(cancel).onPressed, isNull);
    await tap(tester, resume);
    expect(find.text(_a2), findsOneWidget);
  });

  testWidgets('fits 1.3x text, with large enough buttons', (tester) async {
    await pumpSaleApp(
      tester,
      textScale: 1.3,
      signedIn: (app) async => await leaveSaleOpen(app.sales),
    );
    expect(tester.takeException(), isNull);
    for (final button in [resume, cancel]) {
      expect(
        tester.getSize(button).height,
        greaterThanOrEqualTo(KSpacing.minTouchTarget),
      );
    }
  });
}
