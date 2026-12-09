import 'dart:ui' show Tristate;

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/confirm_sheet.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_component.dart';

const List<ChoiceOption<int>> _options = [
  (value: 0, label: 'عيادة'),
  (value: 1, label: 'طبيب أسنان'),
  (value: 2, label: 'طالب'),
];

void main() {
  group('ChoiceChips', () {
    testWidgets('taps select a value; the selected chip says so', (
      tester,
    ) async {
      int? picked;
      await tester.pumpComponent(
        ChoiceChips<int>(
          label: 'نوع الزبون',
          options: _options,
          selected: 1,
          onSelected: (v) => picked = v,
        ),
      );
      await tester.tap(find.text('طالب'));
      expect(picked, 2);
      expect(
        tester.getSemantics(find.text('طبيب أسنان')).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      await tester.expectAccessible();
    });

    testWidgets('shows the error under the chips', (tester) async {
      await tester.pumpComponent(
        ChoiceChips<int>(
          label: 'نوع الزبون',
          options: _options,
          selected: null,
          errorText: 'اختر نوع الزبون.',
          onSelected: (_) {},
        ),
      );
      expect(find.text('اختر نوع الزبون.'), findsOneWidget);
    });

    testWidgets('fits at text scale 1.3', (tester) async {
      await tester.expectNoOverflowAtLargeText(
        ChoiceChips<int>(
          label: 'نوع الزبون',
          options: _options,
          selected: 0,
          onSelected: (_) {},
        ),
      );
    });
  });

  group('MoneyField', () {
    testWidgets('left-to-right digits with the currency suffix', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      String? changed;
      await tester.pumpComponent(
        MoneyField(
          label: 'السقف بالدولار',
          currency: Currency.usd,
          controller: controller,
          onChanged: (v) => changed = v,
        ),
      );
      expect(find.text(r'$'), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.textDirection, TextDirection.ltr);
      expect(
        field.keyboardType,
        const TextInputType.numberWithOptions(decimal: true),
      );
      await tester.enterText(find.byType(TextField), '12.50');
      expect(changed, '12.50');

      await tester.pumpComponent(
        const MoneyField(label: 'السقف بالليرة', currency: Currency.syp),
      );
      expect(find.text('ل.س'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).keyboardType,
        TextInputType.number,
      );
    });
  });

  group('StatusBanner', () {
    testWidgets('offline banner retries; error banner shows the message', (
      tester,
    ) async {
      var retries = 0;
      await tester.pumpComponent(
        Column(
          children: [
            StatusBanner.offline(onRetry: () => retries++),
            const StatusBanner(message: 'تعذّر الحفظ.'),
          ],
        ),
      );
      expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
      expect(find.text('تعذّر الحفظ.'), findsOneWidget);
      await tester.tap(find.text('إعادة المحاولة'));
      expect(retries, 1);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
      await tester.expectAccessible();
    });
  });

  group('showConfirmDialog', () {
    testWidgets('names the target; حذف is true, إلغاء and outside are false', (
      tester,
    ) async {
      final results = <bool>[];
      await tester.pumpComponent(
        Builder(
          builder: (context) => AppButton(
            label: 'افتح',
            onPressed: () async => results.add(
              await showConfirmDialog(
                context: context,
                title: 'حذف د. ليلى حداد؟',
                message: 'سيُحذف نهائياً.',
                confirmLabel: 'حذف',
                cancelLabel: 'إلغاء',
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      expect(find.text('حذف د. ليلى حداد؟'), findsOneWidget);
      await tester.expectAccessible();
      await tester.tap(find.text('حذف'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(results, [true, false, false]);
    });
  });

  group('showConfirmSheet', () {
    Future<List<bool>> open(WidgetTester tester) async {
      final results = <bool>[];
      await tester.pumpComponent(
        Builder(
          builder: (context) => AppButton(
            label: 'حذف',
            onPressed: () async => results.add(
              await showConfirmSheet(
                context: context,
                title: 'حذف الزبون؟',
                message: 'سيُحذف «عيادة الشفاء» نهائيًا.',
                confirmLabel: 'حذف «عيادة الشفاء»',
                cancelLabel: 'إلغاء',
              ),
            ),
          ),
        ),
      );
      return results;
    }

    testWidgets('confirm resolves true, cancel resolves false', (tester) async {
      final results = await open(tester);
      await tester.tap(find.text('حذف'));
      await tester.pumpAndSettle();
      expect(find.text('سيُحذف «عيادة الشفاء» نهائيًا.'), findsOneWidget);
      await tester.tap(find.text('حذف «عيادة الشفاء»'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حذف'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(results, [true, false]);
    });
  });
}
