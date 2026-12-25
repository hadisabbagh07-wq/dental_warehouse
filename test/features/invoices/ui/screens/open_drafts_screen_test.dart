import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/invoices_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/new_sale_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/open_drafts_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/open_draft_row_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/customers_app.dart' show appRouter, settle;
import '../../../../helpers/invoices_app.dart';
import '../../../../helpers/open_drafts.dart';

List<int> _rows(WidgetTester tester) => [
  for (final row in tester.widgetList<OpenDraftRowWidget>(
    find.byType(OpenDraftRowWidget),
  ))
    row.draft.id,
];

void main() {
  testWidgets('the invoices tab opens the list; a row opens that sale', (
    tester,
  ) async {
    final reader = await pumpInvoicesApp(tester);
    final (older, newer) = await seedDrafts(reader.inner);
    await tester.tap(find.text('المسودات'));
    await settle(tester);
    expect(find.byType(OpenDraftsScreen), findsOneWidget);
    expect(_rows(tester), [newer, older]);
    expect(find.text('الحالية'), findsNothing);

    await tester.tap(find.byType(OpenDraftRowWidget).last);
    await settle(tester);
    expect(find.byType(NewSaleScreen), findsOneWidget);
    expect(currentSale().id, older);
    expect(currentSale().items, isNotEmpty);

    // Back: the opened one is marked; the other one is still open.
    appRouter(tester).pop();
    await settle(tester);
    expect(_rows(tester), [newer, older]);
    expect(find.text('الحالية'), findsOneWidget);
    expect(
      tester
          .widget<OpenDraftRowWidget>(find.byType(OpenDraftRowWidget).last)
          .isCurrent,
      isTrue,
    );
  });

  testWidgets('a cancelled sale leaves the list', (tester) async {
    final reader = await pumpInvoicesApp(tester);
    final (older, newer) = await seedDrafts(reader.inner);
    await tester.tap(find.text('المسودات'));
    await settle(tester);
    await tester.tap(find.byType(OpenDraftRowWidget).last);
    await settle(tester);
    await reader.inner.cancel(older);
    await sl<SaleDraftCubit>().reload();
    await settle(tester);
    expect(find.text('انتهت صلاحية هذه الفاتورة'), findsOneWidget);
    appRouter(tester).pop();
    await settle(tester);
    expect(_rows(tester), [newer]);
  });

  testWidgets('a draft that is gone says so and opens nothing', (tester) async {
    final reader = await pumpInvoicesApp(tester);
    final (older, newer) = await seedDrafts(reader.inner);
    await tester.tap(find.text('المسودات'));
    await settle(tester);
    await reader.inner.cancel(older);
    await tester.tap(find.byType(OpenDraftRowWidget).last);
    await settle(tester);
    expect(find.byType(NewSaleScreen), findsNothing);
    expect(find.textContaining('انتهت صلاحية هذه الفاتورة'), findsOneWidget);
    expect(_rows(tester), [newer]);
  });

  testWidgets('empty: the button starts a sale', (tester) async {
    await pumpInvoicesApp(tester, location: '/invoices/drafts', push: true);
    expect(find.text('لا توجد مسودات'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, 'فاتورة مبيع جديدة'));
    await settle(tester);
    expect(find.byType(NewSaleScreen), findsOneWidget);
  });

  testWidgets('offline, then retry', (tester) async {
    final reader = await pumpInvoicesApp(
      tester,
      location: '/invoices/drafts',
      push: true,
      setup: (r) => r.failure = const ApiError(ApiErrorType.network),
    );
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
    reader.failure = null;
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.text('لا توجد مسودات'), findsOneWidget);
  });

  testWidgets('a server error shows its own title', (tester) async {
    await pumpInvoicesApp(
      tester,
      location: '/invoices/drafts',
      push: true,
      setup: (r) => r.failure = const ApiError(ApiErrorType.server),
    );
    expect(find.text('تعذّر تحميل المسودات'), findsOneWidget);
  });

  testWidgets('no overflow at 1.3x text', (tester) async {
    final reader = await pumpInvoicesApp(tester, textScale: 1.3);
    await seedDrafts(reader.inner);
    expect(find.byType(InvoicesScreen), findsOneWidget);
    await tester.tap(find.text('المسودات'));
    await settle(tester);
    expect(_rows(tester), hasLength(2));
    expect(tester.takeException(), isNull);
  });
}
