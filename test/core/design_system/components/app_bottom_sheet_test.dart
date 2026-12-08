import 'package:dental_warehouse/core/design_system/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/design_system/components/app_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

void main() {
  testWidgets('opens with title, content and actions; close dismisses', (
    tester,
  ) async {
    await tester.pumpComponent(
      Builder(
        builder: (context) => AppButton(
          label: 'فتح',
          onPressed: () => showAppBottomSheet<void>(
            context: context,
            title: 'تعديل سعر السطر',
            actions: const [
              AppButton(label: 'حفظ السعر', onPressed: null),
              AppButton(label: 'إلغاء', onPressed: null),
            ],
            child: const Text('يطبق على هذه الفاتورة فقط'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
    expect(find.text('تعديل سعر السطر'), findsOneWidget);
    expect(find.text('يطبق على هذه الفاتورة فقط'), findsOneWidget);
    expect(find.text('حفظ السعر'), findsOneWidget);
    await tester.expectAccessible();

    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.text('تعديل سعر السطر'), findsNothing);
  });

  testWidgets('long content scrolls instead of overflowing', (tester) async {
    await tester.expectNoOverflowAtLargeText(
      SizedBox(
        height: 300,
        child: AppBottomSheet(
          title: 'عنوان طويل جداً للنافذة السفلية لاختبار الالتفاف',
          child: Column(
            children: [for (var i = 0; i < 30; i++) Text('سطر $i')],
          ),
        ),
      ),
    );
  });
}
