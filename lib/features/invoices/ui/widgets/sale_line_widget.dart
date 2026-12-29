import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/components/unit_button.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// One line of the server draft: the name of the price it is sold at
/// ("طبيب" / "طالب"…) with a switch to the other one, quantity stepper, the
/// unit price (tap to change it for this sale), and the line total, all as
/// the server sent them in [currency]. Swipe or the delete icon removes it.
/// Every control is disabled when [enabled] is false (offline, or a change
/// on its way).
class SaleLineWidget extends StatefulWidget {
  const new({
    required this.item,
    required this.currency,
    required this.onQuantity,
    required this.onPrice,
    required this.onRemove,
    required this.onTier,
    this.onUnit,
    this.enabled = true,
    this.soldOut = false,
    super.key,
  });

  final InvoiceItemModel item;
  final Currency currency;
  final ValueChanged<int> onQuantity;

  /// A new unit price in [currency]; the list price restores it. Answers
  /// whether it was sent: false keeps the price field open (the seller
  /// chose "تعديل" on the large-discount warning). Null when the user may
  /// not change prices (`editPrices`): the price is shown, not tappable.
  final Future<bool> Function(MoneyValue price)? onPrice;
  final VoidCallback onRemove;

  /// Sells this line at its other price; no other line changes.
  final ValueChanged<PriceTier> onTier;

  /// Opens the choice of another unit. Null: the product has one unit.
  final VoidCallback? onUnit;
  final bool enabled;

  /// The server refused more and nothing is left: "+" is off and the line
  /// says "نفدت الكمية".
  final bool soldOut;

  @override
  State<SaleLineWidget> createState() => _SaleLineWidgetState();
}

class _SaleLineWidgetState extends State<SaleLineWidget> {
  TextEditingController? _price;
  String? _priceError;

  bool get _editing => _price != null;

  MoneyValue get _unit =>
      widget.item.adjustedUnitPrice.inCurrency(widget.currency);

  MoneyValue? get _listPrice =>
      widget.item.realUnitPrice?.inCurrency(widget.currency);

  void _startEditing() => setState(() {
    _price = TextEditingController(text: AmountInput.formatValue(_unit));
    _priceError = null;
  });

  void _stopEditing() => setState(() {
    _price?.dispose();
    _price = null;
    _priceError = null;
  });

  Future<void> _apply() async {
    switch (AmountInput.parseValue(_price!.text, widget.currency)) {
      case Valid(value: final MoneyValue price):
        final sent = await widget.onPrice?.call(price) ?? false;
        if (sent && mounted && _editing) _stopEditing();
      case Valid():
        setState(() => _priceError = context.l10n.amountInvalid);
      case Invalid(:final fieldErrors):
        setState(
          () => _priceError = context.l10n.fieldError(
            fieldErrors[AmountInput.field]!.first,
          ),
        );
    }
  }

  @override
  void didUpdateWidget(SaleLineWidget old) {
    super.didUpdateWidget(old);
    if (!widget.enabled && _editing) _stopEditing();
  }

  @override
  void dispose() {
    _price?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final item = widget.item;
    final enabled = widget.enabled;

    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          KSpacing.s12,
          KSpacing.s8,
          KSpacing.s4,
          KSpacing.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(top: KSpacing.s8),
                    child: Text(
                      item.productName,
                      style: typo.bodyStrong.copyWith(color: colors.ink),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.removeLine(item.productName),
                  onPressed: enabled ? widget.onRemove : null,
                  icon: Icon(Icons.delete_outline_rounded, color: colors.muted),
                ),
              ],
            ),
            if (item.priceTier case final tier?) ...[
              const SizedBox(height: KSpacing.s4),
              if (item.unitName case final unit?)
                Wrap(
                  spacing: KSpacing.s8,
                  runSpacing: KSpacing.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [_tierSwitch(context, tier), _unitButton(unit)],
                )
              else
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _tierSwitch(context, tier),
                ),
            ] else if (item.unitName case final unit?)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _unitButton(unit),
              ),
            const SizedBox(height: KSpacing.s4),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: KSpacing.s8),
              child: _editing ? _priceEditor(context) : _priceRow(context),
            ),
            const SizedBox(height: KSpacing.s8),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: KSpacing.s8),
              child: Row(
                children: [
                  QuantityStepper(
                    value: item.quantity,
                    max: widget.soldOut ? item.quantity : null,
                    unit: item.unitName,
                    onChanged: enabled ? widget.onQuantity : null,
                  ),
                  const Spacer(),
                  PriceText.value(
                    item.adjustedLineTotal.inCurrency(widget.currency),
                    color: colors.ink,
                  ),
                ],
              ),
            ),
            if (widget.soldOut)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: KSpacing.s4),
                child: Text(
                  l10n.soldOut,
                  style: typo.label.copyWith(color: colors.onDangerTint),
                ),
              ),
          ],
        ),
      ),
    );

    if (!enabled) return card;
    return Dismissible(
      key: ValueKey('sale-line-${item.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => widget.onRemove(),
      background: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.dangerTint,
          borderRadius: KRadii.cardAll,
        ),
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: KSpacing.s20),
            child: Icon(
              Icons.delete_outline_rounded,
              color: colors.onDangerTint,
            ),
          ),
        ),
      ),
      child: card,
    );
  }

  Widget _unitButton(String unit) => UnitButton(
    unit: unit,
    enabled: widget.enabled,
    onTap: widget.item.singleUnit ? null : widget.onUnit,
  );

  /// The two price names of the product's category; the selected one is
  /// the price this line is sold at. A price the product does not have says
  /// "غير محدد" and cannot be chosen.
  Widget _tierSwitch(BuildContext context, PriceTier tier) {
    final l10n = context.l10n;
    final labels = widget.item.priceLabels;
    return Semantics(
      container: true,
      label: l10n.salePriceUsed(l10n.tierShort(labels, tier)),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        // As wide as the two names, not the whole line.
        child: IntrinsicWidth(
          child: SegmentedSwitch<PriceTier>(
            selected: tier,
            onChanged: widget.enabled
                ? (t) {
                    if (t != tier) widget.onTier(t);
                  }
                : null,
            options: [
              for (final t in PriceTier.values)
                if (widget.item.missingPrices.contains(t))
                  SegmentOption(
                    value: t,
                    label: l10n.tierNotSet(l10n.tierShort(labels, t)),
                    enabled: false,
                  )
                else
                  SegmentOption(value: t, label: l10n.tierShort(labels, t)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _priceRow(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final edited = widget.item.isPriceEdited;
    final amount = PriceText.value(
      _unit,
      originalValue: edited ? _listPrice : null,
      size: PriceSize.small,
      color: colors.ink,
    );
    final price = switch (widget.item.unitName) {
      null => amount,
      final unit => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          amount,
          const SizedBox(width: KSpacing.s4),
          Text(
            l10n.unitPer(unit),
            style: context.typo.label.copyWith(color: colors.muted),
          ),
        ],
      ),
    };
    if (widget.onPrice == null) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: KSpacing.minTouchTarget),
        child: Align(alignment: AlignmentDirectional.centerStart, child: price),
      );
    }
    return Wrap(
      spacing: KSpacing.s8,
      runSpacing: KSpacing.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          button: true,
          enabled: widget.enabled,
          label: l10n.editUnitPrice(widget.item.productName),
          child: InkWell(
            borderRadius: KRadii.thumbAll,
            onTap: widget.enabled ? _startEditing : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: KSpacing.minTouchTarget,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  price,
                  if (widget.enabled) ...[
                    const SizedBox(width: KSpacing.s4),
                    Icon(Icons.edit_outlined, size: 18, color: colors.primary),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (edited)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.warningTint,
              borderRadius: KRadii.pillAll,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: KSpacing.s8,
                vertical: KSpacing.s4,
              ),
              child: Text(
                l10n.priceOverridden,
                style: context.typo.label.copyWith(color: colors.onWarningTint),
              ),
            ),
          ),
      ],
    );
  }

  Widget _priceEditor(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyField(
          label: l10n.unitPriceLabel,
          currency: widget.currency,
          controller: _price,
          errorText: _priceError,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: KSpacing.s8),
        Wrap(
          spacing: KSpacing.s8,
          runSpacing: KSpacing.s8,
          children: [
            AppButton(
              label: l10n.applyPrice,
              icon: Icons.check_rounded,
              onPressed: () => unawaited(_apply()),
            ),
            AppButton(
              label: l10n.cancel,
              variant: AppButtonVariant.secondary,
              onPressed: _stopEditing,
            ),
            if (widget.item.isPriceEdited)
              AppButton(
                label: l10n.restoreOriginalPrice,
                variant: AppButtonVariant.ghost,
                onPressed: () {
                  if (_listPrice case final list?) {
                    unawaited(widget.onPrice?.call(list));
                  }
                  _stopEditing();
                },
              ),
          ],
        ),
      ],
    );
  }
}
