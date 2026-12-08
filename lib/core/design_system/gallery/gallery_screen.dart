import 'package:dental_warehouse/core/design_system/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/design_system/components/app_button.dart';
import 'package:dental_warehouse/core/design_system/components/app_search_field.dart';
import 'package:dental_warehouse/core/design_system/components/app_text_field.dart';
import 'package:dental_warehouse/core/design_system/components/bottom_pill_nav.dart';
import 'package:dental_warehouse/core/design_system/components/currency_toggle.dart';
import 'package:dental_warehouse/core/design_system/components/empty_state.dart';
import 'package:dental_warehouse/core/design_system/components/error_state.dart';
import 'package:dental_warehouse/core/design_system/components/hero_summary_card.dart';
import 'package:dental_warehouse/core/design_system/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/design_system/components/price_text.dart';
import 'package:dental_warehouse/core/design_system/components/product_card.dart';
import 'package:dental_warehouse/core/design_system/components/product_thumb.dart';
import 'package:dental_warehouse/core/design_system/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/design_system/components/scan_button.dart';
import 'package:dental_warehouse/core/design_system/components/section_header.dart';
import 'package:dental_warehouse/core/design_system/components/segmented_switch.dart';
import 'package:dental_warehouse/core/design_system/components/stock_badge.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_mode_controller.dart';
import 'package:dental_warehouse/core/design_system/tokens/app_spacing.dart';
import 'package:dental_warehouse/core/money/currency.dart';
import 'package:dental_warehouse/core/money/money.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Dev-only route `/gallery`: every design-system component in every state.
/// Switch theme (System / Light / Dark) and text size (100% / 130%) from
/// the top bar. Sample data is fixed so the page doubles as a visual spec.
class GalleryScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  bool _largeText = false;
  int _qty = 2;
  int _nav = 0;
  Currency _currency = Currency.syp;
  String _tier = 'retail';

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeControllerProvider);
    final scaler = TextScaler.linear(_largeText ? 1.3 : 1);
    return Scaffold(
      appBar: AppBar(
        title: const Text('مكتبة المكوّنات'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(
            AppSpacing.minTouchTarget + AppSpacing.s16 + AppSpacing.s8,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.s16,
              0,
              AppSpacing.s16,
              AppSpacing.s8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedSwitch<ThemeMode>(
                    selected: themeMode,
                    onChanged: (mode) => ref
                        .read(themeModeControllerProvider.notifier)
                        .select(mode),
                    options: const [
                      SegmentOption(value: ThemeMode.system, label: 'النظام'),
                      SegmentOption(value: ThemeMode.light, label: 'فاتح'),
                      SegmentOption(value: ThemeMode.dark, label: 'داكن'),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                SegmentedSwitch<bool>(
                  selected: _largeText,
                  onChanged: (v) => setState(() => _largeText = v),
                  options: const [
                    SegmentOption(value: false, label: '100%'),
                    SegmentOption(value: true, label: '130%'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      body: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: ListView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.s16),
          children: [
            _Section('AppButton', [
              for (final v in AppButtonVariant.values) ...[
                _Label(v.name),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  children: [
                    AppButton(
                      label: 'حفظ وطباعة',
                      onPressed: () {},
                      variant: v,
                    ),
                    AppButton(
                      label: 'حفظ',
                      onPressed: () {},
                      variant: v,
                      isLoading: true,
                    ),
                    AppButton(label: 'حفظ', onPressed: null, variant: v),
                  ],
                ),
              ],
              const _Label('expand + icon'),
              AppButton(
                label: 'إضافة منتج',
                icon: Icons.add_rounded,
                expand: true,
                onPressed: () {},
              ),
            ]),
            _Section('AppSearchField', [
              const AppSearchField(),
              AppSearchField(onScan: () {}),
              AppSearchField(
                controller: TextEditingController(text: 'كومبوزيت'),
                onScan: () {},
              ),
              AppSearchField(onScan: () {}, enabled: false),
            ]),
            const _Section('AppTextField', [
              AppTextField(
                label: 'البريد الإلكتروني',
                ltr: true,
                hintText: 'name@example.com',
              ),
              AppTextField(label: 'كلمة المرور', isPassword: true),
              AppTextField(
                label: 'رقم الهاتف',
                ltr: true,
                errorText: 'أدخل رقم هاتف صحيحًا',
              ),
              AppTextField(label: 'الملاحظات', enabled: false),
            ]),
            _Section('ScanButton', [
              Row(
                children: [
                  ScanButton(onPressed: () {}),
                  const SizedBox(width: AppSpacing.s16),
                  const ScanButton(onPressed: null),
                ],
              ),
            ]),
            const _Section('StockBadge', [
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  StockBadge(level: StockLevel.inStock),
                  StockBadge(level: StockLevel.inStock, quantity: 124),
                  StockBadge(level: StockLevel.low, quantity: 3),
                  StockBadge(level: StockLevel.out),
                ],
              ),
            ]),
            const _Section('PriceText', [
              PriceText(Money.syp(188500), size: PriceSize.large),
              PriceText(Money.usdCents(4992)),
              PriceText(Money.syp(650000), size: PriceSize.small),
              PriceText(Money.syp(160000), original: Money.syp(188500)),
              PriceText(Money.usdCents(4500), original: Money.usdCents(4992)),
            ]),
            _Section('ProductThumb', [
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  for (var i = 0; i < 5; i++)
                    ProductThumb(name: _sampleNames[i], tintIndex: i),
                ],
              ),
            ]),
            _Section('ProductCard', [
              ProductCard(
                name: 'كومبوزيت فيلتك Z350 XT لون A2',
                code: 'CMP-014',
                price: const Money.syp(650000),
                secondaryPrice: const Money.usdCents(5000),
                stockLevel: StockLevel.inStock,
                stockQuantity: 24,
                tintIndex: 0,
                onTap: () {},
                onAdd: () {},
              ),
              ProductCard(
                name: 'إبر تخدير قصيرة 30G',
                code: 'ANS-203',
                price: const Money.syp(160000),
                originalPrice: const Money.syp(188500),
                stockLevel: StockLevel.low,
                stockQuantity: 3,
                tintIndex: 1,
                onAdd: () {},
              ),
              ProductCard(
                name:
                    'قفازات فحص نتريل بدون بودرة مقاس متوسط علبة مئة قطعة '
                    'لون أزرق للاستخدام الطبي',
                code: 'GLV-077',
                price: const Money.syp(95000),
                stockLevel: StockLevel.out,
                tintIndex: 2,
                onAdd: () {},
              ),
              ProductCard.skeleton,
            ]),
            _Section('QuantityStepper', [
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  QuantityStepper(
                    value: _qty,
                    max: 5,
                    onChanged: (v) => setState(() => _qty = v),
                  ),
                  QuantityStepper(value: 1, onChanged: (_) {}),
                  QuantityStepper(value: 5, max: 5, onChanged: (_) {}),
                  const QuantityStepper(value: 2, onChanged: null),
                ],
              ),
            ]),
            _Section('SegmentedSwitch', [
              SegmentedSwitch<String>(
                selected: _tier,
                onChanged: (v) => setState(() => _tier = v),
                options: const [
                  SegmentOption(value: 'retail', label: 'مفرق'),
                  SegmentOption(value: 'student', label: 'طلاب'),
                ],
              ),
              SegmentedSwitch<int>(
                selected: 1,
                onChanged: (_) {},
                options: const [
                  SegmentOption(value: 0, label: 'نقدي'),
                  SegmentOption(value: 1, label: 'جزئي'),
                  SegmentOption(value: 2, label: 'آجل'),
                ],
              ),
              const SegmentedSwitch<int>(
                selected: 0,
                onChanged: null,
                options: [
                  SegmentOption(value: 0, label: 'مفرق'),
                  SegmentOption(value: 1, label: 'طلاب'),
                ],
              ),
            ]),
            _Section('CurrencyToggle', [
              CurrencyToggle(
                selected: _currency,
                onChanged: (c) => setState(() => _currency = c),
              ),
              const CurrencyToggle(selected: Currency.usd, onChanged: null),
            ]),
            const _Section('HeroSummaryCard', [
              HeroSummaryCard(
                title: 'مبيعات اليوم',
                amount: Money.syp(12450000),
                subtitle: '18 فاتورة',
                icon: Icons.receipt_long_rounded,
              ),
              HeroSummaryCard(
                title: 'مبيعات اليوم',
                amount: Money.syp(0),
                isLoading: true,
              ),
            ]),
            _Section('BottomPillNav', [
              for (final i in [0, 2])
                BottomPillNav(
                  items: _navItems,
                  currentIndex: i == 0 ? _nav : i,
                  onSelected: (v) => setState(() => _nav = v),
                  onAction: () {},
                ),
            ]),
            _Section('AppBottomSheet', [
              AppButton(
                label: 'فتح نافذة سفلية',
                variant: AppButtonVariant.secondary,
                onPressed: () => showAppBottomSheet<void>(
                  context: context,
                  title: 'تعديل سعر السطر',
                  actions: [
                    AppButton(
                      label: 'حفظ السعر',
                      onPressed: () => Navigator.pop(context),
                      expand: true,
                    ),
                  ],
                  child: const PriceText(
                    Money.syp(160000),
                    original: Money.syp(188500),
                  ),
                ),
              ),
              const AppBottomSheet(
                title: 'تعديل سعر السطر',
                actions: [AppButton(label: 'حفظ السعر', onPressed: null)],
                child: Text('السعر الجديد يطبَّق على هذه الفاتورة فقط.'),
              ),
            ]),
            _Section('SectionHeader', [
              const SectionHeader(title: 'أحدث الفواتير'),
              SectionHeader(
                title: 'المنتجات',
                actionLabel: 'عرض الكل',
                onAction: () {},
              ),
            ]),
            _Section('EmptyState', [
              EmptyState(
                icon: Icons.search_off_rounded,
                title: 'لا توجد منتجات مطابقة',
                message: 'جرّب اسماً آخر أو امسح المنتج بالكاميرا.',
                actionLabel: 'مسح المنتج',
                onAction: () {},
              ),
            ]),
            _Section('ErrorState', [
              ErrorState(
                title: 'تعذّر تحميل المنتجات',
                message: 'حدث خطأ في الخادم. حاول بعد قليل.',
                onRetry: () {},
              ),
              ErrorState.offline(onRetry: () {}),
            ]),
            const _Section('LoadingSkeleton', [
              SkeletonLine(widthFactor: 0.6),
              LoadingSkeleton(count: 2),
            ]),
          ],
        ),
      ),
    );
  }
}

const _sampleNames = [
  'كومبوزيت فيلتك',
  'إبر تخدير',
  'قفازات نتريل',
  'سنابل حشو',
  'مادة طبعة',
];

const _navItems = [
  PillNavItem(icon: Icons.home_rounded, label: 'الرئيسية'),
  PillNavItem(icon: Icons.inventory_2_rounded, label: 'المنتجات'),
  PillNavItem(icon: Icons.receipt_long_rounded, label: 'الفواتير'),
  PillNavItem(icon: Icons.people_alt_rounded, label: 'العملاء'),
];

class _Section extends StatelessWidget {
  const new(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.s32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title),
          const SizedBox(height: AppSpacing.s8),
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.s12),
            child,
          ],
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: context.typo.caption);
}
