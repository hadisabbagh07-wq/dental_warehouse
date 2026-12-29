import 'dart:async';

import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/confirm_sheet.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_form_fields_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "إضافة منتج" (admin, `Permission.addProduct`). Saving opens the new
/// product's page; leaving with typed changes asks first.
class ProductFormScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) {
      final cubit = sl<ProductFormCubit>(
        param1: context.read<CurrencyCubit>().state,
      );
      unawaited(cubit.load());
      return cubit;
    },
    child: BlocListener<ProductFormCubit, ProductFormState>(
      listenWhen: (_, s) => s is ProductFormSaved,
      listener: (context, s) {
        final product = (s as ProductFormSaved).product;
        // Saved, but the server noticed something (a box text that
        // another product has too).
        if (product.warnings.isNotEmpty) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(product.warnings.join('\n'))));
        }
        context.goNamed(
          Routes.productDetailsName,
          pathParameters: {'id': '${product.id}'},
        );
      },
      child: const _FormView(),
    ),
  );
}

class _FormView extends StatelessWidget {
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
    final cubit = context.read<ProductFormCubit>();
    final state = context.watch<ProductFormCubit>().state;
    final body = switch (state) {
      ProductFormLoading() || ProductFormSaved() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(),
      ),
      ProductFormFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      ProductFormFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.categoriesLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final ProductFormEditing s => ProductFormFieldsWidget(state: s),
    };
    return PopScope(
      canPop: !state.isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeave(context));
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.addProductTitle)),
        body: SafeArea(top: false, child: body),
      ),
    );
  }
}
