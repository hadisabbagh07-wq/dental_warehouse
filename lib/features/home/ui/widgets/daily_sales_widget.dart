import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/hero_summary_card.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:dental_warehouse/features/home/providers/daily_sales/daily_sales_cubit.dart';
import 'package:dental_warehouse/features/home/ui/widgets/seller_sales_row_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// Today's sales on home: the server's total, and for an admin one row per
/// seller. Both currencies are shown as sent.
class DailySalesWidget extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<DailySalesCubit>().state;
    final load = context.read<DailySalesCubit>().load;
    return switch (state) {
      DailySalesLoading() => Semantics(
        label: l10n.loading,
        liveRegion: true,
        child: ExcludeSemantics(
          child: HeroSummaryCard(
            title: l10n.dailySalesTitle,
            amount: const Money.syp(0),
            icon: Icons.insights_rounded,
            isLoading: true,
          ),
        ),
      ),
      DailySalesFailure(error: ApiError(type: ApiErrorType.network)) =>
        ErrorState.offline(onRetry: load),
      DailySalesFailure(:final error) => ErrorState(
        title: l10n.dailySalesLoadError,
        message: l10n.errorMessage(error),
        onRetry: load,
      ),
      DailySalesEmpty(:final staleError) => _Stale(
        error: staleError,
        onRetry: load,
        child: EmptyState(
          icon: Icons.insights_rounded,
          title: l10n.homeEmptyTitle,
          message: l10n.homeEmptyMessage,
        ),
      ),
      DailySalesSuccess(:final report, :final staleError) => _Stale(
        error: staleError,
        onRetry: load,
        child: _Report(report: report),
      ),
    };
  }
}

class _Report extends StatelessWidget {
  const new({required this.report});

  final DailySalesModel report;

  static final _date = DateFormat('yyyy/MM/dd', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currency = context.watch<CurrencyCubit>().state;
    final total = report.total;
    final everyone = report.scope == SalesScope.all;
    final title = everyone ? l10n.dailySalesTitle : l10n.dailySalesOwnTitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeroSummaryCard.value(
          title: '$title · ${_date.format(report.date)}',
          value: total.revenue.inCurrency(currency),
          subtitle: [
            otherCurrencyText(total.revenue, currency),
            l10n.salesInvoicesCount(total.invoicesCount),
            l10n.salesUnitsCount(total.unitsSold),
          ].join(' · '),
          icon: Icons.insights_rounded,
        ),
        if (everyone) ...[
          const SizedBox(height: KSpacing.s16),
          SectionHeader(title: l10n.salesBySeller),
          for (final seller in report.sellers) ...[
            const SizedBox(height: KSpacing.s8),
            SellerSalesRowWidget(seller: seller, currency: currency),
          ],
        ],
      ],
    );
  }
}

/// The side of [pair] that is not in [shown], for text beside it.
String otherCurrencyText(MoneyPair pair, Currency shown) =>
    const MoneyFormatter().formatValueInText(switch (shown) {
      Currency.syp => pair.usd,
      Currency.usd => pair.syp,
    });

/// [child] under a banner when the last reload failed.
class _Stale extends StatelessWidget {
  const new({required this.error, required this.onRetry, required this.child});

  final ApiError? error;
  final VoidCallback onRetry;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (error case final error?) ...[
        if (error.type == ApiErrorType.network)
          StatusBanner.offline(onRetry: onRetry)
        else
          StatusBanner(
            message: context.l10n.errorMessage(error),
            onRetry: onRetry,
          ),
        const SizedBox(height: KSpacing.s12),
      ],
      child,
    ],
  );
}
