import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_state.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The date range as a chip label: "كل التواريخ" or "from – to".
String invoicesRangeLabel(AppLocalizations l10n, InvoicesListQuery query) {
  final from = query.from;
  final to = query.to;
  if (from == null && to == null) return l10n.invoicesAllDatesChip;
  final format = DateFormat('yyyy/MM/dd', 'en');
  final start = format.format(from ?? to!);
  final end = format.format(to ?? from!);
  return start == end ? start : l10n.invoicesRange(start, end);
}

/// The range chip (opens the date-range picker) and, while a range is
/// set, a chip that clears it.
class InvoicesFilterBarWidget extends StatelessWidget {
  const new({
    required this.query,
    required this.onPickRange,
    required this.onClearRange,
    this.onDebtsOnly,
    super.key,
  });

  final InvoicesListQuery query;
  final VoidCallback onPickRange;
  final VoidCallback onClearRange;

  /// Turns "الديون" on or off. Null: this user does not see debts.
  final ValueChanged<bool>? onDebtsOnly;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final range = invoicesRangeLabel(l10n, query);
    return Semantics(
      container: true,
      label: l10n.invoicesFiltersLabel,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: KSpacing.s16,
        ),
        child: Row(
          children: [
            if (onDebtsOnly case final onDebts?) ...[
              SelectChip(
                label: l10n.invoicesDebtsChip,
                selected: query.debtsOnly,
                exclusive: false,
                onTap: () => onDebts(!query.debtsOnly),
              ),
              const SizedBox(width: KSpacing.s8),
            ],
            SelectChip(
              label: range,
              selected: query.hasRange,
              icon: Icons.date_range_rounded,
              exclusive: false,
              semanticsLabel: l10n.invoicesPickRange(range),
              onTap: onPickRange,
            ),
            if (query.hasRange) ...[
              const SizedBox(width: KSpacing.s8),
              SelectChip(
                label: l10n.invoicesClearRange,
                selected: false,
                icon: Icons.close_rounded,
                exclusive: false,
                onTap: onClearRange,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
