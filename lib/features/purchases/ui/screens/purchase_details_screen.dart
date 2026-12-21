import 'dart:async';

import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_details/purchase_details_cubit.dart';
import 'package:dental_warehouse/features/purchases/ui/widgets/purchase_details_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One purchase invoice (admin): its details and lines (product,
/// quantity, stock now). No cost, line total or total.
class PurchaseDetailsScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<PurchaseDetailsCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: const _DetailsView(),
  );
}

class _DetailsView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PurchaseDetailsCubit>();
    final state = context.watch<PurchaseDetailsCubit>().state;
    void back() => context.canPop()
        ? context.pop()
        : context.goNamed(Routes.purchasesName);
    final body = switch (state) {
      PurchaseDetailsLoading() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      PurchaseDetailsNotFound() => CenteredScroll(
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: l10n.purchaseNotFoundTitle,
          message: l10n.purchaseNotFoundMessage,
          actionLabel: l10n.backToPurchases,
          onAction: back,
        ),
      ),
      PurchaseDetailsFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      PurchaseDetailsFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.purchaseLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      PurchaseDetailsSuccess(:final purchase) => PurchaseDetailsWidget(
        purchase: purchase,
      ),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.purchaseDetailsTitle)),
      body: SafeArea(top: false, child: body),
    );
  }
}
