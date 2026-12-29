import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/products/data/models/unit_model.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The units of a product: the base one, then up to two bigger ones with how
/// many base units they hold, their prices (in [currency]) and barcode.
/// Shared by "إضافة منتج" and "وحدات المنتج".
class UnitsFieldsWidget extends StatelessWidget {
  const new({
    required this.options,
    required this.draft,
    required this.labels,
    required this.currency,
    required this.fieldErrors,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final List<UnitModel> options;
  final UnitsDraft draft;

  /// The names of the product's two prices.
  final PriceNames labels;
  final Currency currency;
  final Map<String, List<String>> fieldErrors;
  final bool enabled;

  /// The new units, and the field that changed (null: a row came or went).
  final void Function(UnitsDraft draft, String? field) onChanged;

  String? _nameOf(int? unitId) =>
      options.where((u) => u.id == unitId).firstOrNull?.name;

  /// The units no other row uses.
  List<ChoiceOption<int>> _free(int? own) {
    final used = {?draft.base, for (final r in draft.extra) ?r.unitId}
      ..remove(own);
    return [
      for (final u in options)
        if (!used.contains(u.id)) (value: u.id, label: u.name),
    ];
  }

  String? _error(AppLocalizations l10n, String field) =>
      switch (fieldErrors[field]) {
        [ProductDraftError.barcodeTaken, final owner, ...] => l10n.barcodeTaken(
          owner,
        ),
        [final first, ...] => l10n.fieldError(first),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = context.typo.label.copyWith(color: context.colors.muted);
    const gap = SizedBox(height: KSpacing.s16);
    final baseField = UnitsDraft.fieldOf(0, UnitsDraft.unitField);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.unitsHint, style: muted),
        gap,
        ChoiceChips<int>(
          label: l10n.unitBaseLabel,
          options: _free(draft.base),
          selected: draft.base,
          errorText: _error(l10n, baseField),
          onSelected: (id) => onChanged(draft.withBase(id), baseField),
        ),
        const SizedBox(height: KSpacing.s8),
        Text(l10n.unitBaseHint, style: muted),
        for (final (i, row) in draft.extra.indexed) ...[
          gap,
          _ExtraUnit(
            key: ValueKey('unit-row-${row.key}'),
            number: i + 1,
            row: row,
            baseName: _nameOf(draft.base),
            options: _free(row.unitId),
            labels: labels,
            currency: currency,
            enabled: enabled,
            errorOf: (field) => _error(l10n, UnitsDraft.fieldOf(i + 1, field)),
            onChanged: (row, field) => onChanged(
              draft.replaced(row),
              UnitsDraft.fieldOf(i + 1, field),
            ),
            onRemove: () => onChanged(draft.without(row.key), null),
          ),
        ],
        if (draft.extra.length < UnitsDraft.maxExtra) ...[
          gap,
          AppButton(
            label: l10n.unitExtraAdd,
            icon: Icons.add_rounded,
            variant: AppButtonVariant.secondary,
            onPressed: enabled ? () => onChanged(draft.added(), null) : null,
          ),
        ],
      ],
    );
  }
}

class _ExtraUnit extends StatefulWidget {
  const new({
    required this.number,
    required this.row,
    required this.baseName,
    required this.options,
    required this.labels,
    required this.currency,
    required this.enabled,
    required this.errorOf,
    required this.onChanged,
    required this.onRemove,
    super.key,
  });

  final int number;
  final UnitRow row;
  final String? baseName;
  final List<ChoiceOption<int>> options;
  final PriceNames labels;
  final Currency currency;
  final bool enabled;
  final String? Function(String field) errorOf;
  final void Function(UnitRow row, String field) onChanged;
  final VoidCallback onRemove;

  @override
  State<_ExtraUnit> createState() => _ExtraUnitState();
}

class _ExtraUnitState extends State<_ExtraUnit> {
  late final UnitRow _start = widget.row;
  late final _factor = TextEditingController(text: _start.factor);
  late final _first = TextEditingController(text: _start.firstPrice);
  late final _second = TextEditingController(text: _start.secondPrice);
  late final _barcode = TextEditingController(text: _start.barcode);

  @override
  void dispose() {
    for (final c in [_factor, _first, _second, _barcode]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _scan() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final outcome = await context.pushNamed<ScanOutcomeModel>(
      Routes.scanName,
      extra: const ScanRequestModel.barcode(),
    );
    final code = outcome?.code;
    if (code == null || !mounted) return;
    _barcode.text = code;
    _change((r) => r.copyWith(barcode: code), UnitsDraft.barcodeField);
  }

  void _change(UnitRow Function(UnitRow) f, String field) =>
      widget.onChanged(f(widget.row), field);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final enabled = widget.enabled;
    const gap = SizedBox(height: KSpacing.s12);

    Widget price(
      PriceTier tier,
      String field,
      TextEditingController controller,
      UnitRow Function(UnitRow, String) set,
    ) => MoneyField(
      label: l10n.unitPriceOf(l10n.tierLong(widget.labels, tier)),
      currency: widget.currency,
      controller: controller,
      optional: true,
      errorText: widget.errorOf(field),
      textInputAction: TextInputAction.next,
      onChanged: enabled ? (t) => _change((r) => set(r, t), field) : null,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          KSpacing.s12,
          KSpacing.s4,
          KSpacing.s12,
          KSpacing.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.unitExtraTitle(widget.number),
                    style: context.typo.bodyStrong.copyWith(color: colors.ink),
                  ),
                ),
                IconButton(
                  tooltip: l10n.unitRemove,
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: colors.danger,
                  onPressed: enabled ? widget.onRemove : null,
                ),
              ],
            ),
            ChoiceChips<int>(
              label: l10n.unitNameLabel,
              options: widget.options,
              selected: widget.row.unitId,
              errorText: widget.errorOf(UnitsDraft.unitField),
              onSelected: (id) =>
                  _change((r) => r.copyWith(unitId: id), UnitsDraft.unitField),
            ),
            gap,
            AppTextField(
              label: switch (widget.baseName) {
                final base? => l10n.unitFactorLabel(base),
                null => l10n.unitFactorPlain,
              },
              controller: _factor,
              ltr: true,
              tabularFigures: true,
              enabled: enabled,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              errorText: widget.errorOf(UnitsDraft.factorField),
              onChanged: (t) =>
                  _change((r) => r.copyWith(factor: t), UnitsDraft.factorField),
            ),
            gap,
            price(
              PriceTier.first,
              UnitsDraft.firstField,
              _first,
              (r, t) => r.copyWith(firstPrice: t),
            ),
            gap,
            price(
              PriceTier.second,
              UnitsDraft.secondField,
              _second,
              (r, t) => r.copyWith(secondPrice: t),
            ),
            gap,
            AppTextField(
              label: l10n.productBarcodeLabel,
              controller: _barcode,
              ltr: true,
              enabled: enabled,
              textInputAction: TextInputAction.next,
              errorText: widget.errorOf(UnitsDraft.barcodeField),
              action: IconButton(
                tooltip: l10n.scanBarcodeAction,
                icon: Icon(
                  Icons.qr_code_scanner_rounded,
                  color: enabled ? colors.primaryStrong : colors.muted,
                ),
                onPressed: enabled ? () => unawaited(_scan()) : null,
              ),
              onChanged: (t) => _change(
                (r) => r.copyWith(barcode: t),
                UnitsDraft.barcodeField,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
