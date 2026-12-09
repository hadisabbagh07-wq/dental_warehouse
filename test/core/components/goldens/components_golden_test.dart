@Tags(['golden'])
library;

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/bottom_pill_nav.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/confirm_sheet.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/hero_summary_card.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

/// One golden per component, three variants each:
/// light RTL, dark RTL, and light at text scale 1.3.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  void noop() {}
  const gap = SizedBox(height: 12);

  final specimens = <String, Widget>{
    'app_button': Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The original four; `danger` has its own specimen below.
        for (final v in [
          AppButtonVariant.primary,
          AppButtonVariant.dark,
          AppButtonVariant.secondary,
          AppButtonVariant.ghost,
        ]) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AppButton(label: 'حفظ وطباعة', onPressed: noop, variant: v),
              AppButton(
                label: 'حفظ',
                onPressed: noop,
                variant: v,
                isLoading: true,
              ),
              AppButton(label: 'حفظ', onPressed: null, variant: v),
            ],
          ),
          gap,
        ],
        AppButton(
          label: 'إضافة منتج',
          icon: Icons.add_rounded,
          expand: true,
          onPressed: noop,
        ),
      ],
    ),
    'app_text_field': Column(
      children: [
        AppTextField(
          label: 'البريد الإلكتروني',
          ltr: true,
          controller: TextEditingController(text: 'worker@demo.local'),
        ),
        gap,
        AppTextField(
          label: 'كلمة المرور',
          isPassword: true,
          controller: TextEditingController(text: 'Worker123!'),
        ),
        gap,
        const AppTextField(
          label: 'رقم الهاتف',
          ltr: true,
          hintText: '09xxxxxxxx',
          errorText: 'أدخل رقم هاتف صحيحًا',
        ),
        gap,
        const AppTextField(label: 'الملاحظات', enabled: false),
      ],
    ),
    'app_search_field': Column(
      children: [
        const AppSearchField(),
        gap,
        AppSearchField(
          controller: TextEditingController(text: 'كومبوزيت'),
          onScan: noop,
        ),
        gap,
        AppSearchField(onScan: noop, enabled: false),
      ],
    ),
    'scan_button': const Row(
      children: [
        ScanButton(onPressed: _noop),
        SizedBox(width: 16),
        ScanButton(onPressed: null),
      ],
    ),
    'stock_badge': const Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        StockBadge(level: StockLevel.inStock),
        StockBadge(level: StockLevel.inStock, quantity: 124),
        StockBadge(level: StockLevel.low, quantity: 3),
        StockBadge(level: StockLevel.out),
      ],
    ),
    'price_text': const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PriceText(Money.syp(188500), size: PriceSize.large),
        PriceText(Money.usdCents(4992)),
        PriceText(Money.syp(650000), size: PriceSize.small),
        PriceText(Money.syp(160000), original: Money.syp(188500)),
        PriceText(Money.usdCents(4500), original: Money.usdCents(4992)),
      ],
    ),
    'product_thumb': Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (i, name) in const [
          'كومبوزيت فيلتك',
          'إبر تخدير',
          'قفازات نتريل',
          'سنابل حشو',
          'مادة طبعة',
        ].indexed)
          ProductThumb(name: name, tintIndex: i),
      ],
    ),
    'product_card': Column(
      children: [
        ProductCard(
          name: 'كومبوزيت فيلتك Z350 XT لون A2',
          code: 'CMP-014',
          price: const Money.syp(650000),
          secondaryPrice: const Money.usdCents(5000),
          stockLevel: StockLevel.inStock,
          stockQuantity: 24,
          tintIndex: 0,
          onAdd: noop,
        ),
        gap,
        ProductCard(
          name: 'إبر تخدير قصيرة 30G',
          code: 'ANS-203',
          price: const Money.syp(160000),
          originalPrice: const Money.syp(188500),
          stockLevel: StockLevel.low,
          stockQuantity: 3,
          tintIndex: 1,
          onAdd: noop,
        ),
        gap,
        ProductCard(
          name:
              'قفازات فحص نتريل بدون بودرة مقاس متوسط علبة مئة قطعة '
              'لون أزرق للاستخدام الطبي',
          price: const Money.syp(95000),
          stockLevel: StockLevel.out,
          tintIndex: 2,
          onAdd: noop,
        ),
        gap,
        ProductCard.skeleton,
      ],
    ),
    'quantity_stepper': Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        QuantityStepper(value: 2, max: 5, onChanged: (_) {}),
        QuantityStepper(value: 1, onChanged: (_) {}),
        QuantityStepper(value: 5, max: 5, onChanged: (_) {}),
        const QuantityStepper(value: 2, onChanged: null),
      ],
    ),
    'segmented_switch': Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedSwitch<int>(
          selected: 0,
          onChanged: (_) {},
          options: const [
            SegmentOption(value: 0, label: 'مفرق'),
            SegmentOption(value: 1, label: 'طلاب'),
          ],
        ),
        gap,
        SegmentedSwitch<int>(
          selected: 1,
          onChanged: (_) {},
          options: const [
            SegmentOption(value: 0, label: 'نقدي'),
            SegmentOption(value: 1, label: 'جزئي'),
            SegmentOption(value: 2, label: 'آجل'),
          ],
        ),
        gap,
        const SegmentedSwitch<int>(
          selected: 0,
          onChanged: null,
          options: [
            SegmentOption(value: 0, label: 'مفرق'),
            SegmentOption(value: 1, label: 'طلاب'),
          ],
        ),
      ],
    ),
    'currency_toggle': Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CurrencyToggle(selected: Currency.syp, onChanged: (_) {}),
        gap,
        const CurrencyToggle(selected: Currency.usd, onChanged: null),
      ],
    ),
    'hero_summary_card': const Column(
      children: [
        HeroSummaryCard(
          title: 'مبيعات اليوم',
          amount: Money.syp(12450000),
          subtitle: '18 فاتورة',
          icon: Icons.receipt_long_rounded,
        ),
        SizedBox(height: 12),
        HeroSummaryCard(
          title: 'مبيعات اليوم',
          amount: Money.syp(0),
          isLoading: true,
        ),
      ],
    ),
    'bottom_pill_nav': Column(
      children: [
        for (final i in [0, 2])
          BottomPillNav(
            items: const [
              PillNavItem(icon: Icons.home_rounded, label: 'الرئيسية'),
              PillNavItem(icon: Icons.inventory_2_rounded, label: 'المنتجات'),
              PillNavItem(icon: Icons.receipt_long_rounded, label: 'الفواتير'),
              PillNavItem(icon: Icons.people_alt_rounded, label: 'العملاء'),
            ],
            currentIndex: i,
            onSelected: (_) {},
            onAction: noop,
          ),
      ],
    ),
    'app_bottom_sheet': const AppBottomSheet(
      title: 'تعديل سعر السطر',
      actions: [AppButton(label: 'حفظ السعر', onPressed: _noop, expand: true)],
      child: PriceText(Money.syp(160000), original: Money.syp(188500)),
    ),
    'section_header': Column(
      children: [
        const SectionHeader(title: 'أحدث الفواتير'),
        SectionHeader(
          title: 'المنتجات',
          actionLabel: 'عرض الكل',
          onAction: noop,
        ),
      ],
    ),
    'empty_state': EmptyState(
      icon: Icons.search_off_rounded,
      title: 'لا توجد منتجات مطابقة',
      message: 'جرّب اسماً آخر أو امسح المنتج بالكاميرا.',
      actionLabel: 'مسح المنتج',
      onAction: noop,
    ),
    'error_state': Column(
      children: [
        ErrorState(
          title: 'تعذّر تحميل المنتجات',
          message: 'حدث خطأ في الخادم. حاول بعد قليل.',
          onRetry: noop,
        ),
        ErrorState.offline(onRetry: noop),
      ],
    ),
    'loading_skeleton': const Column(
      children: [
        SkeletonLine(widthFactor: 0.6),
        SizedBox(height: 12),
        LoadingSkeleton(count: 2),
      ],
    ),
    'choice_chips': Column(
      children: [
        ChoiceChips<int>(
          label: 'نوع الزبون',
          options: _customerTypes,
          selected: 2,
          onSelected: (_) {},
        ),
        gap,
        ChoiceChips<int>(
          label: 'نوع الزبون',
          options: _customerTypes,
          selected: null,
          errorText: 'اختر نوع الزبون.',
          onSelected: (_) {},
        ),
      ],
    ),
    'money_field': Column(
      children: [
        MoneyField(
          label: 'السقف بالدولار',
          currency: Currency.usd,
          controller: TextEditingController(text: '1500.00'),
        ),
        gap,
        const MoneyField(label: 'السقف بالليرة', currency: Currency.syp),
        gap,
        MoneyField(
          label: 'السقف بالليرة',
          currency: Currency.syp,
          controller: TextEditingController(text: '12.5'),
          errorText: 'المبلغ بالليرة بلا كسور.',
        ),
      ],
    ),
    'status_banner': Column(
      children: [
        StatusBanner.offline(onRetry: noop),
        gap,
        StatusBanner(
          message: 'حدث خطأ في الخادم. حاول بعد قليل.',
          onRetry: noop,
        ),
        gap,
        const StatusBanner(message: 'تعذّر الحفظ. تحقّق من البيانات.'),
      ],
    ),
    'multi_choice_chips': MultiChoiceChips<int>(
      label: 'المخزون',
      options: const [
        (value: 0, label: 'متوفر'),
        (value: 1, label: 'منخفض'),
        (value: 2, label: 'نفد'),
      ],
      selected: const {1, 2},
      onToggled: (_) {},
    ),
    'status_banner_notice': StatusBanner.notice(
      message: 'الأسعار بالدولار: تعذّر جلب سعر الصرف.',
      onRetry: noop,
    ),
    'product_card_tiers': const ProductCard(
      name: 'كومبوزيت ضوئي فيلتك Z350 XT لون A2',
      code: 'CMP-101',
      price: Money.syp(585000),
      priceLabel: 'مفرق',
      otherTier: (label: 'طلاب', price: Money.syp(520000)),
      stockLevel: StockLevel.low,
      stockQuantity: 6,
      tintIndex: 0,
    ),
    'confirm_sheet': const AppBottomSheet(
      title: 'حذف الزبون؟',
      actions: [
        AppButton(
          label: 'حذف «عيادة الشفاء»',
          icon: Icons.delete_outline_rounded,
          variant: AppButtonVariant.dark,
          onPressed: _noop,
        ),
        AppButton(
          label: 'إلغاء',
          variant: AppButtonVariant.secondary,
          onPressed: _noop,
        ),
      ],
      child: ConfirmSheetMessage(
        message: 'سيُحذف «عيادة الشفاء» وبياناته نهائيًا.',
      ),
    ),
    'app_button_danger': Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        AppButton(
          label: 'حذف الزبون',
          icon: Icons.delete_outline_rounded,
          onPressed: noop,
          variant: AppButtonVariant.danger,
        ),
        AppButton(
          label: 'حذف',
          onPressed: noop,
          variant: AppButtonVariant.danger,
          isLoading: true,
        ),
        const AppButton(
          label: 'حذف',
          onPressed: null,
          variant: AppButtonVariant.danger,
        ),
      ],
    ),
    'confirm_dialog': ConfirmDialog(
      title: 'حذف د. ليلى حداد؟',
      message: 'سيُحذف من قائمة الزبائن نهائياً. لا يمكن التراجع عن ذلك.',
      confirmLabel: 'حذف',
      cancelLabel: 'إلغاء',
      onConfirm: noop,
      onCancel: noop,
    ),
  };

  for (final MapEntry(key: name, value: widget) in specimens.entries) {
    for (final (variant, dark, scale) in [
      ('light', false, 1.0),
      ('dark', true, 1.0),
      ('light_text130', false, 1.3),
    ]) {
      testWidgets('$name $variant', (tester) async {
        const boundary = ValueKey('golden');
        await tester.pumpComponent(
          widget,
          dark: dark,
          textScale: scale,
          boundaryKey: boundary,
        );
        // Let indeterminate spinners draw a visible arc.
        await tester.pump(const Duration(milliseconds: 400));
        await expectLater(
          find.byKey(boundary),
          matchesGoldenFile('${name}_$variant.png'),
        );
      });
    }
  }
}

void _noop() {}

const List<ChoiceOption<int>> _customerTypes = [
  (value: 0, label: 'عيادة'),
  (value: 1, label: 'طبيب أسنان'),
  (value: 2, label: 'طالب'),
  (value: 3, label: 'أخرى'),
];
