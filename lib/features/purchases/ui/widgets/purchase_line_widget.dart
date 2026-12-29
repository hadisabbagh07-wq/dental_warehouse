import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_unit_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/purchase_draft.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_form/purchase_form_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// One purchase line being typed: the product (or the barcode the server
/// will look up), quantity, unit cost (sent once, never shown after
/// saving) and optional new selling prices named by the product's
/// category. [index] is the line's position, which names its errors
/// (`items.N.unit_cost`).
class PurchaseLineWidget extends StatefulWidget {
  const new({
    required this.line,
    required this.index,
    required this.state,
    super.key,
  });

  final PurchaseFormLine line;
  final int index;
  final PurchaseFormEditing state;

  @override
  State<PurchaseLineWidget> createState() => _LineState();
}

class _LineState extends State<PurchaseLineWidget> {
  /// "قطعة", "علبة = 10 قطع".
  String _unitLabel(AppLocalizations l10n, ProductUnitModel unit) {
    if (unit.isBase) return unit.name;
    final base = widget.line.units.where((u) => u.isBase).firstOrNull;
    final pieces = l10n.quantityIn(base?.name, unit.factor);
    return '${unit.name} ${l10n.unitEquals(pieces)}';
  }

  /// "سعر الطبيب الجديد (علبة، اختياري)": the price of the chosen unit.
  String _newPrice(AppLocalizations l10n, PriceTier tier, String? unit) {
    final name = l10n.tierLong(widget.line.labels, tier);
    return unit == null
        ? l10n.purchaseNewPriceLabel(name)
        : l10n.purchaseNewPriceOf(name, unit);
  }

  late final PurchaseFormLine _start = widget.line;
  late final _quantity = TextEditingController(text: _start.quantity);
  late final _cost = TextEditingController(text: _start.unitCost);
  late final _first = TextEditingController(text: _start.firstPrice);
  late final _second = TextEditingController(text: _start.secondPrice);

  @override
  void dispose() {
    for (final c in [_quantity, _cost, _first, _second]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<PurchaseFormCubit>();
    final s = widget.state;
    final line = widget.line;
    final idle = !s.submitting;
    final currency = s.values.currency;
    String? errorOf(String field) =>
        switch (s.fieldErrors[PurchaseDraft.lineField(widget.index, field)]) {
          [final first, ...] => l10n.fieldError(first),
          _ => null,
        };
    void on(String field, PurchaseFormLine Function(PurchaseFormLine) f) =>
        cubit.editLine(line.key, field, f);
    final unit = line.unit?.name;
    final barcode = line.barcode;
    final title = line.name ?? l10n.purchaseLineBarcode(barcode ?? '');
    final subtitle = line.name == null ? null : line.productCode;
    final lineError =
        errorOf(PurchaseDraft.barcodeField) ??
        errorOf(PurchaseDraft.productField);

    Widget money(
      String field,
      String label,
      TextEditingController controller,
      PurchaseFormLine Function(PurchaseFormLine, String) set, {
      bool optional = false,
    }) => MoneyField(
      optional: optional,
      key: ValueKey('${line.key}-$field'),
      label: label,
      currency: currency,
      controller: controller,
      errorText: errorOf(field),
      textInputAction: TextInputAction.next,
      onChanged: idle ? (t) => on(field, (l) => set(l, t)) : null,
    );

    const gap = SizedBox(height: KSpacing.s12);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(
          color: lineError == null ? colors.border : colors.danger,
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          KSpacing.s12,
          KSpacing.s4,
          KSpacing.s4,
          KSpacing.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: KSpacing.s8),
                      Text(
                        title,
                        style: typo.bodyStrong.copyWith(color: colors.ink),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          textDirection: TextDirection.ltr,
                          style: typo.label.copyWith(color: colors.muted),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.purchaseRemoveLine(title),
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: colors.danger,
                  onPressed: idle ? () => cubit.removeLine(line.key) : null,
                ),
              ],
            ),
            if (lineError != null)
              Text(lineError, style: typo.label.copyWith(color: colors.danger)),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: KSpacing.s8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (line.units.length > 1) ...[
                    gap,
                    ChoiceChips<int>(
                      label: l10n.unitNameLabel,
                      options: [
                        for (final u in line.units)
                          (value: u.id, label: _unitLabel(l10n, u)),
                      ],
                      selected: line.unitId,
                      errorText: errorOf(PurchaseDraft.unitField),
                      onSelected: (id) => on(
                        PurchaseDraft.unitField,
                        (l) => l.copyWith(unitId: id),
                      ),
                    ),
                  ],
                  gap,
                  AppTextField(
                    key: ValueKey('${line.key}-quantity'),
                    label: unit == null
                        ? l10n.purchaseLineQuantityLabel
                        : l10n.purchaseLineQuantityOf(unit),
                    controller: _quantity,
                    ltr: true,
                    tabularFigures: true,
                    enabled: idle,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    errorText: errorOf(PurchaseDraft.quantityField),
                    onChanged: (t) => on(
                      PurchaseDraft.quantityField,
                      (l) => l.copyWith(quantity: t),
                    ),
                  ),
                  gap,
                  money(
                    PurchaseDraft.unitCostField,
                    unit == null
                        ? l10n.purchaseUnitCostLabel
                        : l10n.purchaseUnitCostOf(unit),
                    _cost,
                    (l, t) => l.copyWith(unitCost: t),
                  ),
                  gap,
                  money(
                    PurchaseDraft.firstPriceField,
                    _newPrice(l10n, PriceTier.first, unit),
                    _first,
                    (l, t) => l.copyWith(firstPrice: t),
                    optional: true,
                  ),
                  gap,
                  money(
                    PurchaseDraft.secondPriceField,
                    _newPrice(l10n, PriceTier.second, unit),
                    _second,
                    (l, t) => l.copyWith(secondPrice: t),
                    optional: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
