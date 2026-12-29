import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/confirm_sheet.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/products/providers/units_edit/units_edit_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/units_fields_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "وحدات المنتج" (admin, `Permission.editProductUnits`): the base unit and
/// up to two bigger ones. Pops with `true` once saved.
class ProductUnitsScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final int id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<UnitsEditCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: BlocListener<UnitsEditCubit, UnitsEditState>(
      listenWhen: (_, s) => s is UnitsEditSaved,
      listener: (context, _) => context.canPop()
          ? context.pop(true)
          : context.goNamed(
              Routes.productDetailsName,
              pathParameters: {'id': '$id'},
            ),
      child: const _UnitsView(),
    ),
  );
}

class _UnitsView extends StatelessWidget {
  const new();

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
    context.canPop() ? context.pop() : context.goNamed(Routes.productsName);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<UnitsEditCubit>();
    final state = context.watch<UnitsEditCubit>().state;
    final body = switch (state) {
      UnitsEditLoading() || UnitsEditSaved() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(),
      ),
      UnitsEditNotFound() => CenteredScroll(
        child: EmptyState(
          icon: Icons.inventory_2_outlined,
          title: l10n.productNotFoundTitle,
          message: l10n.productNotFoundMessage,
          actionLabel: l10n.backToCatalog,
          onAction: () => context.goNamed(Routes.productsName),
        ),
      ),
      UnitsEditFailure(:final error) when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      UnitsEditFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.unitsLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final UnitsEditEditing s => _Form(state: s),
    };
    return PopScope(
      canPop: !state.isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeave(context));
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.unitsTitle)),
        body: SafeArea(top: false, child: body),
      ),
    );
  }
}

class _Form extends StatelessWidget {
  const new({required this.state});

  final UnitsEditEditing state;

  /// Saving an empty list deletes the units: asked first.
  Future<void> _save(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<UnitsEditCubit>();
    if (state.draft.isEmpty) {
      final ok = await showConfirmDialog(
        context: context,
        title: l10n.unitsRemoveTitle,
        message: l10n.unitsRemoveMessage,
        confirmLabel: l10n.unitsRemoveConfirm,
        cancelLabel: l10n.cancel,
      );
      if (!ok || cubit.isClosed) return;
    }
    await cubit.save();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<UnitsEditCubit>();
    final s = state;
    final idle = !s.saving;
    final error = s.error;
    const gap = SizedBox(height: KSpacing.s16);
    return ListView(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      children: [
        Text(
          s.product.name,
          style: context.typo.title.copyWith(color: context.colors.ink),
        ),
        const SizedBox(height: KSpacing.s8),
        UnitsFieldsWidget(
          options: s.options,
          draft: s.draft,
          labels: s.product.priceLabels,
          currency: UnitsEditCubit.currencyOf(s.product),
          fieldErrors: s.fieldErrors,
          enabled: idle,
          onChanged: (draft, field) => cubit.edit(draft, field: field),
        ),
        if (!s.draft.isEmpty && !s.initial.isEmpty) ...[
          gap,
          AppButton(
            label: l10n.unitsRemoveAll,
            variant: AppButtonVariant.ghost,
            onPressed: idle ? () => cubit.edit(const UnitsDraft()) : null,
          ),
        ],
        const SizedBox(height: KSpacing.s24),
        if (error != null) ...[
          if (error.type == ApiErrorType.network)
            const StatusBanner.offline()
          else
            StatusBanner(message: l10n.errorMessage(error)),
          const SizedBox(height: KSpacing.s12),
        ],
        AppButton(
          label: l10n.unitsSave,
          icon: Icons.check_rounded,
          isLoading: s.saving,
          onPressed: idle && s.isDirty ? () => unawaited(_save(context)) : null,
        ),
      ],
    );
  }
}
