import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_rejection_model.dart';
import 'package:material_ui/material_ui.dart';

/// One product on the sale: quantity stepper capped at the stock, the unit
/// price (tap to change it for this sale only), the line total and any
/// problem. Swipe or the delete icon removes it.
class SaleLineWidget extends StatefulWidget {
  const new({
    required this.line,
    required this.priced,
    required this.onQuantity,
    required this.onPrice,
    required this.onRemove,
    this.rejected = const {},
    super.key,
  });

  final SaleDraftLineModel line;
  final PricedLine priced;
  final ValueChanged<int> onQuantity;

  /// Null restores the base price.
  final ValueChanged<Money?> onPrice;
  final VoidCallback onRemove;

  /// What the server refused on this line at the last save.
  final Set<SaleLineProblem> rejected;

  @override
  State<SaleLineWidget> createState() => _SaleLineWidgetState();
}

class _SaleLineWidgetState extends State<SaleLineWidget> {
  TextEditingController? _price;
  String? _priceError;

  bool get _editing => _price != null;

  void _startEditing() => setState(() {
    _price = TextEditingController(
      text: AmountInput.format(widget.priced.unitPrice),
    );
    _priceError = null;
  });

  void _stopEditing() => setState(() {
    _price?.dispose();
    _price = null;
    _priceError = null;
  });

  void _apply() {
    final currency = widget.priced.unitPrice.currency;
    switch (AmountInput.parse(_price!.text, currency)) {
      case Valid(value: final Money price):
        widget.onPrice(price);
        _stopEditing();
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
  void dispose() {
    _price?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final line = widget.line;
    final priced = widget.priced;
    final atCap = line.quantity >= line.stockAvailable;
    // The stepper never goes below 1, so quantityBelowOne has no copy.
    final problems = {
      for (final issue in priced.issues)
        ?switch (issue) {
          LineIssue.belowCost => l10n.lineBelowCost,
          LineIssue.exceedsStock => l10n.lineExceedsStock,
          LineIssue.negativePrice => l10n.lineNegativePrice,
          LineIssue.quantityBelowOne => null,
        },
      for (final problem in widget.rejected) saleLineProblemText(l10n, problem),
    };

    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(
          color: problems.isEmpty ? colors.border : colors.danger,
        ),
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
                      line.name,
                      style: typo.bodyStrong.copyWith(color: colors.ink),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.removeLine(line.name),
                  onPressed: widget.onRemove,
                  icon: Icon(Icons.delete_outline_rounded, color: colors.muted),
                ),
              ],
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
                    value: line.quantity,
                    max: line.stockAvailable,
                    onChanged: widget.onQuantity,
                  ),
                  const Spacer(),
                  PriceText(priced.total, color: colors.ink),
                ],
              ),
            ),
            if (atCap) ...[
              const SizedBox(height: KSpacing.s4),
              Text(
                l10n.onlyNInStock(line.stockAvailable),
                style: typo.label.copyWith(color: colors.onWarningTint),
              ),
            ],
            for (final problem in problems) ...[
              const SizedBox(height: KSpacing.s8),
              Text(problem, style: typo.label.copyWith(color: colors.danger)),
            ],
          ],
        ),
      ),
    );

    return Dismissible(
      key: ValueKey('sale-line-${line.productId.value}'),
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

  Widget _priceRow(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final priced = widget.priced;
    return Wrap(
      spacing: KSpacing.s8,
      runSpacing: KSpacing.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          button: true,
          label: l10n.editUnitPrice(widget.line.name),
          child: InkWell(
            borderRadius: KRadii.thumbAll,
            onTap: _startEditing,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: KSpacing.minTouchTarget,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PriceText(
                    priced.unitPrice,
                    original: priced.overridden ? priced.basePrice : null,
                    size: PriceSize.small,
                    color: colors.ink,
                  ),
                  const SizedBox(width: KSpacing.s4),
                  Icon(Icons.edit_outlined, size: 18, color: colors.primary),
                ],
              ),
            ),
          ),
        ),
        if (priced.overridden)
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
          currency: widget.priced.unitPrice.currency,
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
              onPressed: _apply,
            ),
            AppButton(
              label: l10n.cancel,
              variant: AppButtonVariant.secondary,
              onPressed: _stopEditing,
            ),
            if (widget.priced.overridden)
              AppButton(
                label: l10n.restoreOriginalPrice,
                variant: AppButtonVariant.ghost,
                onPressed: () {
                  widget.onPrice(null);
                  _stopEditing();
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// The copy for a line the server refused.
String saleLineProblemText(AppLocalizations l10n, SaleLineProblem problem) =>
    switch (problem) {
      SaleLineProblem.insufficientStock => l10n.lineNowOutOfStock,
      SaleLineProblem.belowCost => l10n.lineBelowCost,
      SaleLineProblem.productNotFound => l10n.lineProductGone,
      SaleLineProblem.invalidQuantity => l10n.lineInvalidQuantity,
    };
