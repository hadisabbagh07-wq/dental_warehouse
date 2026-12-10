import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_badges_widget.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The day of the list as a chip label: "اليوم", "أمس" or the date.
String invoiceDayLabel(AppLocalizations l10n, DateTime day, DateTime today) {
  if (day == today) return l10n.invoicesToday;
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return l10n.invoicesYesterday;
  }
  return DateFormat('yyyy/MM/dd', 'en').format(day);
}

/// One scrolling row: the day chip (or "البحث يشمل كل التواريخ" while
/// searching), then the payment-type and return-status chips.
class InvoicesFilterBarWidget extends StatelessWidget {
  const new({
    required this.query,
    required this.today,
    required this.onPickDay,
    required this.onToggleType,
    required this.onToggleStatus,
    super.key,
  });

  final InvoiceListQueryModel query;
  final DateTime today;
  final VoidCallback onPickDay;
  final ValueChanged<PaymentType> onToggleType;
  final ValueChanged<ReturnStatus> onToggleStatus;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final day = invoiceDayLabel(l10n, query.day, today);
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
            if (query.searchesAllDates)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: KSpacing.s4),
                child: Text(
                  l10n.invoicesAllDates,
                  style: context.typo.label.copyWith(
                    color: context.colors.muted,
                  ),
                ),
              )
            else
              SelectChip(
                label: day,
                selected: query.day != today,
                icon: Icons.calendar_today_rounded,
                exclusive: false,
                semanticsLabel: l10n.invoicesChangeDay(day),
                onTap: onPickDay,
              ),
            for (final t in PaymentType.values) ...[
              const SizedBox(width: KSpacing.s8),
              SelectChip(
                label: l10n.paymentType(t),
                selected: query.types.contains(t),
                exclusive: false,
                onTap: () => onToggleType(t),
              ),
            ],
            for (final s in const [
              ReturnStatus.full,
              ReturnStatus.partial,
            ]) ...[
              const SizedBox(width: KSpacing.s8),
              SelectChip(
                label: l10n.returnStatus(s)!,
                selected: query.statuses.contains(s),
                exclusive: false,
                onTap: () => onToggleStatus(s),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
