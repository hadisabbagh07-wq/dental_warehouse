import 'dart:async';

import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/sale_error_text.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/providers/open_drafts/open_drafts_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_row_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/open_draft_row_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "المسودات": the sales this seller left open and that have not expired.
/// A row makes that draft the current sale and opens it; the sale open
/// before stays on the server until it expires.
class OpenDraftsScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionCubit>().state.user;
    // The route guard only opens this screen for a signed-in seller.
    if (user == null) return const SizedBox.shrink();
    return BlocProvider(
      create: (_) {
        final cubit = sl<OpenDraftsCubit>(param1: user.id.value);
        unawaited(cubit.load());
        return cubit;
      },
      child: const _OpenDraftsView(),
    );
  }
}

/// The id of the sale open now, null when there is none.
int? _currentId(SaleDraftState sale) => switch (sale) {
  SaleDraftReady(:final invoice) => invoice.id,
  _ => null,
};

class _OpenDraftsView extends StatefulWidget {
  const new();

  @override
  State<_OpenDraftsView> createState() => _OpenDraftsViewState();
}

class _OpenDraftsViewState extends State<_OpenDraftsView> {
  OpenDraftsCubit get _cubit => context.read<OpenDraftsCubit>();

  Future<void> _open(int draftId) async {
    final error = await _cubit.open(draftId);
    if (!mounted) return;
    if (error == null) return await _openSale();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(saleErrorText(context.l10n, error))),
      );
  }

  /// The sale changes the draft's total: read the list again after it.
  Future<void> _openSale() async {
    await context.pushNamed<Object?>(Routes.newSaleName);
    if (mounted) unawaited(_cubit.refresh());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = _cubit;
    return BlocListener<SaleDraftCubit, SaleDraftState>(
      // Sold, cancelled or expired on the sale screen above this one.
      listenWhen: (a, b) => _currentId(a) != null && _currentId(b) == null,
      listener: (_, _) => unawaited(cubit.refresh()),
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.draftsTitle)),
        body: BlocBuilder<OpenDraftsCubit, OpenDraftsState>(
          builder: (context, state) => switch (state) {
            OpenDraftsLoading() => const SingleChildScrollView(
              padding: EdgeInsetsDirectional.all(KSpacing.s16),
              child: InvoiceRowsSkeletonWidget(count: 3),
            ),
            OpenDraftsEmpty() => CenteredScroll(
              child: EmptyState(
                icon: Icons.edit_note_rounded,
                title: l10n.draftsEmptyTitle,
                message: l10n.draftsEmptyMessage,
                actionLabel: l10n.newSaleInvoice,
                onAction: () => unawaited(_openSale()),
              ),
            ),
            OpenDraftsFailure(:final error)
                when error.type == ApiErrorType.network =>
              CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
            OpenDraftsFailure(:final error) => CenteredScroll(
              child: ErrorState(
                title: l10n.draftsLoadError,
                message: l10n.errorMessage(error),
                onRetry: cubit.load,
              ),
            ),
            final OpenDraftsSuccess s => _DraftList(
              state: s,
              onOpen: (id) => unawaited(_open(id)),
            ),
          },
        ),
      ),
    );
  }
}

class _DraftList extends StatelessWidget {
  const new({required this.state, required this.onOpen});

  final OpenDraftsSuccess state;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<OpenDraftsCubit>();
    final currency = context.watch<CurrencyCubit>().state;
    final current = _currentId(context.watch<SaleDraftCubit>().state);
    final stale = state.staleError;
    return RefreshIndicator(
      onRefresh: cubit.refresh,
      child: SafeArea(
        top: false,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsetsDirectional.all(KSpacing.s16),
          itemCount: state.drafts.length + 1,
          separatorBuilder: (_, i) =>
              SizedBox(height: i == 0 && stale == null ? 0 : KSpacing.s8),
          itemBuilder: (context, i) {
            if (i == 0) {
              return switch (stale) {
                null => const SizedBox.shrink(),
                ApiError(type: ApiErrorType.network) => StatusBanner.offline(
                  onRetry: cubit.refresh,
                ),
                final error => StatusBanner(
                  message: context.l10n.errorMessage(error),
                  onRetry: cubit.refresh,
                ),
              };
            }
            final draft = state.drafts[i - 1];
            return OpenDraftRowWidget(
              draft: draft,
              currency: currency,
              isCurrent: draft.id == current,
              isOpening: draft.id == state.openingId,
              onTap: state.openingId == null ? () => onOpen(draft.id) : null,
            );
          },
        ),
      ),
    );
  }
}
