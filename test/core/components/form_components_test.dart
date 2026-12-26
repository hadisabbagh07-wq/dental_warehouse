import 'dart:ui' show Tristate;

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/confirm_sheet.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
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

  group('MoneyField grouping (Saleh, Phase 4a review)', () {
    late TextEditingController controller;
    final changes = <String>[];

    Future<void> pump(WidgetTester tester, Currency currency) async {
      controller = TextEditingController();
      addTearDown(controller.dispose);
      changes.clear();
      await tester.pumpComponent(
        MoneyField(
          label: 'المبلغ',
          currency: currency,
          controller: controller,
          onChanged: changes.add,
        ),
      );
      await tester.showKeyboard(find.byType(TextField));
    }

    /// What the keyboard sends: [text] with the cursor at [cursor].
    Future<void> send(WidgetTester tester, String text, int cursor) async {
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: cursor),
        ),
      );
      await tester.pump();
    }

    Money? parsed(Currency currency) =>
        switch (AmountInput.parse(controller.text, currency)) {
          Valid(:final value) => value,
          Invalid() => fail('"${controller.text}" did not parse'),
        };

    testWidgets('typing 1000000 shows 1,000,000 and parses back', (
      tester,
    ) async {
      await pump(tester, Currency.syp);
      var text = '';
      for (final d in '1000000'.split('')) {
        await send(tester, '${controller.text}$d', controller.text.length + 1);
        text = controller.text;
      }
      expect(text, '1,000,000');
      expect(controller.selection.baseOffset, text.length);
      expect(changes.last, '1,000,000');
      expect(parsed(Currency.syp), const Money.syp(1000000));
    });

    testWidgets('paste: a formatted dollar amount and Arabic digits', (
      tester,
    ) async {
      await pump(tester, Currency.usd);
      await send(tester, r'$12,500.75', 10);
      expect(controller.text, '12,500.75');
      expect(controller.selection.baseOffset, 9);
      expect(parsed(Currency.usd), const Money.usdCents(1250075));

      await pump(tester, Currency.syp);
      await send(tester, '٢٥٠٠٠٠٠', 7);
      expect(controller.text, '2,500,000');
      expect(parsed(Currency.syp), const Money.syp(2500000));
    });

    testWidgets('delete: a digit regroups; backspace over a comma deletes '
        'the digit before it', (tester) async {
      await pump(tester, Currency.syp);
      await send(tester, '1250000', 7);
      expect(controller.text, '1,250,000');
      // Backspace at the end.
      await send(tester, '1,250,00', 8);
      expect(controller.text, '125,000');
      expect(controller.selection.baseOffset, 7);
      // Cursor after "125,", backspace deletes the comma → the 5 goes.
      await send(tester, '125000', 3);
      expect(controller.text, '12,000');
      expect(controller.selection.baseOffset, 2);
      expect(parsed(Currency.syp), const Money.syp(12000));
    });

    testWidgets('typing in the middle keeps the cursor after the new digit', (
      tester,
    ) async {
      await pump(tester, Currency.syp);
      await send(tester, '12345', 5);
      expect(controller.text, '12,345');
      // "9" typed after "12,".
      await send(tester, '12,9345', 4);
      expect(controller.text, '129,345');
      expect(controller.selection.baseOffset, 3);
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
    testWidgets('no cancel label: a single button', (tester) async {
      await tester.pumpComponent(
        ConfirmDialog(
          title: 'السعر أقل من المسموح',
          message: 'أقل سعر مسموح 526,500 ل.س.',
          confirmLabel: 'تعديل',
          confirmIcon: null,
          onConfirm: () {},
          onCancel: () {},
        ),
      );
      expect(find.byType(AppButton), findsOneWidget);
      await tester.expectAccessible();
    });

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
