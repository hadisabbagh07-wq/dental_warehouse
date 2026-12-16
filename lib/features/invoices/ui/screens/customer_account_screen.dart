import 'dart:async';

import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/providers/customer_account/customer_account_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/open_invoice_row_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A customer's account (Admin): what they owe, overdue, store credit and
/// net balance, and their open invoices, each opening the invoice (where
/// "تسديد دين" is). Every figure is the server's, in the display currency.
class CustomerAccountScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final CustomerId id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<CustomerAccountCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: const _AccountView(),
  );
}

class _AccountView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<CustomerAccountCubit>();
    final state = context.watch<CustomerAccountCubit>().state;
    void back() => context.canPop()
        ? context.pop()
        : context.goNamed(Routes.customersName);
    final body = switch (state) {
      CustomerAccountLoading() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      CustomerAccountFailure(:final error)
          when error.type == ApiErrorType.permission =>
        CenteredScroll(
          child: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: l10n.accountForbiddenTitle,
            message: l10n.accountForbiddenMessage,
            actionLabel: l10n.back,
            onAction: back,
          ),
        ),
      CustomerAccountFailure(:final error)
          when error.type == ApiErrorType.notFound =>
        CenteredScroll(
          child: EmptyState(
            icon: Icons.person_off_outlined,
            title: l10n.customerNotFoundTitle,
            message: l10n.customerNotFoundMessage,
            actionLabel: l10n.back,
            onAction: back,
          ),
        ),
      CustomerAccountFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      CustomerAccountFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.accountLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final CustomerAccountSuccess s => _Account(state: s),
    };
    final title = switch (state) {
      CustomerAccountSuccess(:final account) => l10n.accountTitle(
        account.customer.name,
      ),
      _ => l10n.accountScreenTitle,
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Account extends StatelessWidget {
  const new({required this.state});

  final CustomerAccountSuccess state;

  Future<void> _open(BuildContext context, int id) async {
    final cubit = context.read<CustomerAccountCubit>();
    await context.pushNamed<Object?>(
      Routes.invoiceDetailsName,
      pathParameters: {'id': '$id'},
    );
    // A payment on the invoice changes the account.
    unawaited(cubit.refresh());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final cubit = context.read<CustomerAccountCubit>();
    final currency = context.watch<CurrencyCubit>().state;
    const formatter = MoneyFormatter();
    final a = state.account;
    final stale = state.staleError;
    // As PriceText: "$" before the number; SYP follows the RTL text.
    final usd = currency == Currency.usd;
    String money(MoneyPair pair) =>
        formatter.formatValue(pair.inCurrency(currency));

    return RefreshIndicator(
      onRefresh: cubit.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsetsDirectional.all(KSpacing.s16),
        children: [
          if (stale != null) ...[
            if (stale.type == ApiErrorType.network)
              StatusBanner.offline(onRetry: cubit.refresh)
            else
              StatusBanner(
                message: l10n.errorMessage(stale),
                onRetry: cubit.refresh,
              ),
            const SizedBox(height: KSpacing.s12),
          ],
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceAlt,
              borderRadius: KRadii.cardAll,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(KSpacing.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.accountOutstanding,
                    style: typo.label.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: KSpacing.s4),
                  PriceText.value(
                    a.outstandingDebt.inCurrency(currency),
                    size: PriceSize.large,
                  ),
                  const SizedBox(height: KSpacing.s4),
                  Text(
                    l10n.debtEquivalent(
                      formatter.formatValueInText(
                        a.outstandingDebt.inCurrency(currency.other),
                      ),
                    ),
                    style: typo.label.copyWith(color: colors.muted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: KSpacing.s12),
          InfoCard(
            title: l10n.debtsSection,
            children: [
              InfoLine(
                label: l10n.accountOverdue,
                value: money(a.overdueDebt),
                ltr: usd,
              ),
              InfoLine(
                label: l10n.accountCredit,
                value: money(a.credit),
                ltr: usd,
              ),
              InfoLine(
                label: l10n.accountNetBalance,
                value: money(a.netBalance),
                ltr: usd,
              ),
              InfoLine(
                label: l10n.accountInvoiced,
                value: money(a.invoiced),
                ltr: usd,
              ),
              InfoLine(label: l10n.accountPaid, value: money(a.paid), ltr: usd),
            ],
          ),
          const SizedBox(height: KSpacing.s16),
          Text(
            l10n.accountOpenInvoices(a.openInvoicesCount),
            style: typo.title.copyWith(color: colors.ink),
          ),
          const SizedBox(height: KSpacing.s8),
          if (a.openInvoices.isEmpty)
            Text(
              l10n.accountNoOpenInvoices,
              style: typo.body.copyWith(color: colors.muted),
            ),
          for (final i in a.openInvoices) ...[
            OpenInvoiceRowWidget(
              invoice: i,
              currency: currency,
              onTap: () => unawaited(_open(context, i.id)),
            ),
            const SizedBox(height: KSpacing.s8),
          ],
        ],
      ),
    );
  }
}
