import 'dart:async';

import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_audit_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_audit/invoice_audit_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_badges_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// "سجل التعديلات" (`correctPayment`): every payment correction of the
/// invoice, with when, who, from what to what and why.
class InvoiceAuditScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final SaleInvoiceId id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<InvoiceAuditCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: const _AuditView(),
  );
}

class _AuditView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<InvoiceAuditCubit>();
    final state = context.watch<InvoiceAuditCubit>().state;
    final body = switch (state) {
      InvoiceAuditLoading() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 2),
      ),
      InvoiceAuditEmpty() => CenteredScroll(
        child: EmptyState(
          icon: Icons.history_rounded,
          title: l10n.auditEmptyTitle,
          message: l10n.auditEmptyMessage,
        ),
      ),
      InvoiceAuditFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      InvoiceAuditFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.auditLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      InvoiceAuditSuccess(:final entries) => ListView.separated(
        padding: const EdgeInsetsDirectional.all(KSpacing.s16),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(height: KSpacing.s12),
        // Newest first on screen.
        itemBuilder: (_, i) => _Entry(entry: entries[entries.length - 1 - i]),
      ),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.auditTitle)),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Entry extends StatelessWidget {
  const new({required this.entry});

  final InvoiceAuditEntryModel entry;

  static final _date = DateFormat('yyyy/MM/dd  HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    const formatter = MoneyFormatter();
    final muted = typo.label.copyWith(color: colors.muted);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsetsDirectional.all(KSpacing.s16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: KRadii.cardAll,
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.auditChange(
                l10n.paymentType(entry.before.type),
                l10n.paymentType(entry.after.type),
              ),
              style: typo.bodyStrong.copyWith(color: colors.ink),
            ),
            const SizedBox(height: KSpacing.s4),
            Text(
              l10n.auditAmounts(
                formatter.format(entry.after.paid),
                formatter.format(entry.after.debtAdded),
              ),
              style: muted,
            ),
            const SizedBox(height: KSpacing.s8),
            Text(
              l10n.auditReason(entry.reason),
              style: typo.body.copyWith(color: colors.ink),
            ),
            const SizedBox(height: KSpacing.s8),
            Row(
              children: [
                Expanded(child: Text(l10n.auditBy(entry.byName), style: muted)),
                Text(
                  _date.format(entry.at.toLocal()),
                  textDirection: TextDirection.ltr,
                  style: muted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
