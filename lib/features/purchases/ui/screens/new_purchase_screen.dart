import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/confirm_sheet.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/validation/purchase_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_form/purchase_form_cubit.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_product_search/purchase_product_search_cubit.dart';
import 'package:dental_warehouse/features/purchases/ui/widgets/purchase_form_info_widget.dart';
import 'package:dental_warehouse/features/purchases/ui/widgets/purchase_line_widget.dart';
import 'package:dental_warehouse/features/purchases/ui/widgets/purchase_product_search_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "فاتورة شراء جديدة" (admin, `Permission.managePurchases`): the
/// supplier and date, then products found by search (or added by
/// barcode) with quantity, unit cost and optional new prices. Saving
/// sends `POST /purchases` once and opens the purchase, which shows no
/// cost. Popped, the form returns the new purchase's id. Leaving with
/// typed changes asks first.
class NewPurchaseScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (context) =>
            sl<PurchaseFormCubit>(param1: context.read<CurrencyCubit>().state),
      ),
      BlocProvider(create: (_) => sl<PurchaseProductSearchCubit>()),
    ],
    child: BlocListener<PurchaseFormCubit, PurchaseFormState>(
      listenWhen: (_, s) => s is PurchaseFormSaved,
      // Back to the list, which reloads and opens the purchase; opened
      // directly, the purchase replaces the form.
      listener: (context, s) {
        final id = (s as PurchaseFormSaved).purchase.id;
        if (context.canPop()) {
          context.pop(id);
        } else {
          context.goNamed(
            Routes.purchaseDetailsName,
            pathParameters: {'id': '$id'},
          );
        }
      },
      child: const _FormView(),
    ),
  );
}

class _FormView extends StatelessWidget {
  const new();

  /// Field errors that have a place on the form; any other one is shown
  /// above the save button.
  static bool _placed(String field) =>
      const {
        PurchaseDraft.supplierField,
        PurchaseDraft.supplierInvoiceField,
        PurchaseDraft.notesField,
        PurchaseDraft.purchasedAtField,
        PurchaseDraft.itemsField,
      }.contains(field) ||
      RegExp(
        r'^items\.\d+\.(quantity|unit_cost|first_price|second_price|barcode|product_id)$',
      ).hasMatch(field);

  Future<void> _confirmLeave(BuildContext context) async {
    final l10n = context.l10n;
    final leave = await showConfirmSheet(
      context: context,
      title: l10n.discardChangesTitle,
      message: l10n.discardChangesMessage,
      confirmLabel: l10n.discardChanges,
      cancelLabel: l10n.keepEditing,
    );
    if (!leave || !context.mounted) return;
    context.canPop() ? context.pop() : context.goNamed(Routes.purchasesName);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<PurchaseFormCubit>();
    final state = context.watch<PurchaseFormCubit>().state;
    final s = switch (state) {
      final PurchaseFormEditing s => s,
      // Saved: the purchase opens in place of the form.
      PurchaseFormSaved() => null,
    };
    final idle = s != null && !s.submitting;
    final itemsError = switch (s?.fieldErrors[PurchaseDraft.itemsField]) {
      [final first, ...] => l10n.fieldError(first),
      _ => null,
    };
    final otherErrors = [
      for (final e
          in s?.fieldErrors.entries ?? <MapEntry<String, List<String>>>[])
        if (!_placed(e.key) && e.value.isNotEmpty)
          l10n.fieldError(e.value.first),
    ];
    final error = s?.error;
    final muted = typo.label.copyWith(color: colors.muted);

    return PopScope(
      canPop: !state.isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeave(context));
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.newPurchaseInvoice)),
        body: SafeArea(
          top: false,
          child: s == null
              ? const SizedBox.shrink()
              : ListView(
                  padding: const EdgeInsetsDirectional.all(KSpacing.s16),
                  children: [
                    PurchaseFormInfoWidget(state: s),
                    const SizedBox(height: KSpacing.s8),
                    SectionHeader(title: l10n.purchaseLinesTitle),
                    PurchaseProductSearchWidget(enabled: idle),
                    const SizedBox(height: KSpacing.s12),
                    if (itemsError != null) ...[
                      Text(
                        itemsError,
                        style: typo.label.copyWith(color: colors.danger),
                      ),
                      const SizedBox(height: KSpacing.s8),
                    ],
                    if (s.values.lines.isEmpty)
                      Text(l10n.purchaseNoLinesHint, style: muted),
                    for (final (i, line) in s.values.lines.indexed) ...[
                      PurchaseLineWidget(
                        key: ValueKey(line.key),
                        line: line,
                        index: i,
                        state: s,
                      ),
                      const SizedBox(height: KSpacing.s12),
                    ],
                    Text(l10n.costPriceHint, style: muted),
                    const SizedBox(height: KSpacing.s24),
                    for (final message in otherErrors) ...[
                      StatusBanner(message: message),
                      const SizedBox(height: KSpacing.s12),
                    ],
                    if (error != null) ...[
                      if (error.type == ApiErrorType.network)
                        const StatusBanner.offline()
                      else
                        StatusBanner(message: l10n.errorMessage(error)),
                      const SizedBox(height: KSpacing.s12),
                    ],
                    AppButton(
                      label: l10n.savePurchase,
                      icon: Icons.check_rounded,
                      isLoading: s.submitting,
                      onPressed: idle ? () => unawaited(cubit.submit()) : null,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
