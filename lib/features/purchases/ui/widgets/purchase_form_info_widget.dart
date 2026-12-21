import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/validation/purchase_draft.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_form/purchase_form_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The purchase's own fields: supplier, the supplier's invoice number,
/// the date (today unless changed), the amounts' currency, whether the
/// products take this purchase's unit cost, and notes.
class PurchaseFormInfoWidget extends StatefulWidget {
  const new({required this.state, super.key});

  final PurchaseFormEditing state;

  @override
  State<PurchaseFormInfoWidget> createState() => _InfoState();
}

class _InfoState extends State<PurchaseFormInfoWidget> {
  late final PurchaseFormValues _start = widget.state.values;
  late final _supplier = TextEditingController(text: _start.supplierName);
  late final _invoice = TextEditingController(
    text: _start.supplierInvoiceNumber,
  );
  late final _notes = TextEditingController(text: _start.notes);

  static final _date = DateFormat('yyyy/MM/dd', 'en');

  @override
  void dispose() {
    for (final c in [_supplier, _invoice, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate(DateTime? current) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? today,
      firstDate: DateTime(today.year - 1),
      lastDate: today,
    );
    if (picked != null && mounted) {
      context.read<PurchaseFormCubit>().edit(
        PurchaseDraft.purchasedAtField,
        (v) => v.copyWith(purchasedAt: picked),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<PurchaseFormCubit>();
    final s = widget.state;
    final v = s.values;
    final idle = !s.submitting;
    String? errorOf(String field) => switch (s.fieldErrors[field]) {
      [final first, ...] => l10n.fieldError(first),
      _ => null,
    };
    Widget text(
      String field,
      String label,
      TextEditingController controller,
      PurchaseFormValues Function(PurchaseFormValues, String) set, {
      String? hint,
      int maxLines = 1,
    }) => AppTextField(
      label: label,
      controller: controller,
      hintText: hint,
      maxLines: maxLines,
      enabled: idle,
      keyboardType: maxLines > 1 ? TextInputType.multiline : null,
      textInputAction: maxLines > 1 ? null : TextInputAction.next,
      errorText: errorOf(field),
      onChanged: (t) => cubit.edit(field, (v) => set(v, t)),
    );

    const gap = SizedBox(height: KSpacing.s16);
    final date = v.purchasedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        text(
          PurchaseDraft.supplierField,
          l10n.purchaseSupplierNameLabel,
          _supplier,
          (v, t) => v.copyWith(supplierName: t),
        ),
        gap,
        text(
          PurchaseDraft.supplierInvoiceField,
          l10n.purchaseSupplierInvoiceLabel,
          _invoice,
          (v, t) => v.copyWith(supplierInvoiceNumber: t),
          hint: l10n.purchaseOptionalHint,
        ),
        gap,
        Text(l10n.purchaseDateLabel, style: typo.label),
        const SizedBox(height: KSpacing.s8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            label: l10n.purchaseDateChange,
            child: AppButton(
              label: date == null ? l10n.purchaseDateToday : _date.format(date),
              icon: Icons.event_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: idle ? () => unawaited(_pickDate(date)) : null,
            ),
          ),
        ),
        if (errorOf(PurchaseDraft.purchasedAtField) case final e?) ...[
          const SizedBox(height: KSpacing.s4),
          Text(e, style: typo.label.copyWith(color: colors.danger)),
        ],
        gap,
        Text(l10n.purchaseCurrencyLabel, style: typo.label),
        const SizedBox(height: KSpacing.s8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CurrencyToggle(
            selected: v.currency,
            onChanged: idle ? cubit.setCurrency : null,
          ),
        ),
        gap,
        MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.purchaseUpdateCostLabel,
                      style: typo.bodyStrong.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: KSpacing.s4),
                    Text(
                      l10n.purchaseUpdateCostHint,
                      style: typo.label.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: KSpacing.s12),
              Switch(
                value: v.updateCostPrice,
                onChanged: idle
                    ? (on) => cubit.edit(
                        'update_cost_price',
                        (v) => v.copyWith(updateCostPrice: on),
                      )
                    : null,
              ),
            ],
          ),
        ),
        gap,
        text(
          PurchaseDraft.notesField,
          l10n.purchaseNotesLabel,
          _notes,
          (v, t) => v.copyWith(notes: t),
          hint: l10n.purchaseOptionalHint,
          maxLines: 3,
        ),
      ],
    );
  }
}
