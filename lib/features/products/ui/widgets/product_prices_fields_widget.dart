import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The prices of a new product: their currency, the cost (typed once,
/// never shown after saving) and the two sale prices, named by the chosen
/// category ("سعر الطبيب" / "سعر الطالب"…). The sale prices wait for a
/// category, so they never carry a generic name.
class ProductPricesFieldsWidget extends StatefulWidget {
  const new({required this.state, super.key});

  final ProductFormEditing state;

  @override
  State<ProductPricesFieldsWidget> createState() => _PricesState();
}

class _PricesState extends State<ProductPricesFieldsWidget> {
  late final ProductFormValues _start = widget.state.values;
  late final _cost = TextEditingController(text: _start.costPrice);
  late final _first = TextEditingController(text: _start.firstPrice);
  late final _second = TextEditingController(text: _start.secondPrice);

  @override
  void dispose() {
    for (final c in [_cost, _first, _second]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<ProductFormCubit>();
    final s = widget.state;
    final idle = !s.submitting;
    final currency = s.values.currency;
    final labels = s.priceLabels;
    String? errorOf(String field) => switch (s.fieldErrors[field]) {
      [final first, ...] => l10n.fieldError(first),
      _ => null,
    };
    // A new currency keeps the typed text; it is checked again on save.
    Widget money(
      String field,
      String label,
      TextEditingController controller,
      ProductFormValues Function(ProductFormValues, String) set,
    ) => MoneyField(
      key: ValueKey(field),
      label: label,
      currency: currency,
      controller: controller,
      errorText: errorOf(field),
      textInputAction: TextInputAction.next,
      onChanged: idle ? (t) => cubit.edit(field, (v) => set(v, t)) : null,
    );

    const gap = SizedBox(height: KSpacing.s16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.priceCurrencyLabel, style: typo.label),
        const SizedBox(height: KSpacing.s8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CurrencyToggle(
            selected: currency,
            onChanged: idle ? cubit.setCurrency : null,
          ),
        ),
        gap,
        money(
          ProductDraft.costField,
          l10n.costPriceLabel,
          _cost,
          (v, t) => v.copyWith(costPrice: t),
        ),
        const SizedBox(height: KSpacing.s4),
        Text(
          l10n.costPriceHint,
          style: typo.label.copyWith(color: colors.muted),
        ),
        gap,
        if (labels == null)
          Text(
            l10n.productPricesNeedCategory,
            key: const ValueKey('prices-need-category'),
            style: typo.body.copyWith(color: colors.muted),
          )
        else ...[
          money(
            ProductDraft.firstField,
            l10n.tierLong(labels, PriceTier.first),
            _first,
            (v, t) => v.copyWith(firstPrice: t),
          ),
          gap,
          money(
            ProductDraft.secondField,
            l10n.tierLong(labels, PriceTier.second),
            _second,
            (v, t) => v.copyWith(secondPrice: t),
          ),
        ],
      ],
    );
  }
}
