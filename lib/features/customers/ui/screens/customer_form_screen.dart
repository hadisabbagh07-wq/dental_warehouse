import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/confirm_sheet.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/customers/providers/customer_form/customer_form_cubit.dart';
import 'package:dental_warehouse/features/customers/providers/customer_form/customer_form_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Add ([id] null) or edit a customer. Leaving with unsaved changes asks
/// first. A `403` on edit says the edit is not available for this account.
class CustomerFormScreen extends StatelessWidget {
  const new({this.id, super.key});

  final CustomerId? id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<CustomerFormCubit>(param1: (id: id));
      unawaited(cubit.load());
      return cubit;
    },
    child: BlocListener<CustomerFormCubit, CustomerFormState>(
      listenWhen: (_, s) => s is CustomerFormSaved,
      listener: (context, s) => context.canPop()
          ? context.pop((s as CustomerFormSaved).customer)
          : context.goNamed(Routes.customersName),
      child: _FormView(isEdit: id != null),
    ),
  );
}

class _FormView extends StatelessWidget {
  const new({required this.isEdit});

  final bool isEdit;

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
    context.canPop() ? context.pop() : context.goNamed(Routes.customersName);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<CustomerFormCubit>();
    final state = context.watch<CustomerFormCubit>().state;
    final body = switch (state) {
      CustomerFormLoading() || CustomerFormSaved() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      CustomerFormFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      CustomerFormFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.customerLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final CustomerFormEditing s => _Fields(state: s, isEdit: isEdit),
    };
    return PopScope(
      canPop: !state.isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeave(context));
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEdit ? l10n.editCustomerTitle : l10n.addCustomerTitle),
        ),
        body: SafeArea(top: false, child: body),
      ),
    );
  }
}

class _Fields extends StatefulWidget {
  const new({required this.state, required this.isEdit});

  final CustomerFormEditing state;
  final bool isEdit;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  late final CustomerFormValues _start = widget.state.values;
  late final _name = TextEditingController(text: _start.name);
  late final _phone = TextEditingController(text: _start.phone);
  late final _address = TextEditingController(text: _start.address);
  late final _shopName = TextEditingController(text: _start.shopName);
  late final _notes = TextEditingController(text: _start.notes);

  @override
  void dispose() {
    for (final c in [_name, _phone, _shopName, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<CustomerFormCubit>();
    final s = widget.state;
    final priceTier = s.values.priceTier;
    String? errorOf(String field) => switch (s.fieldErrors[field]) {
      [final first, ...] => l10n.fieldError(first),
      _ => null,
    };
    ValueChanged<String> on(
      String field,
      CustomerFormValues Function(CustomerFormValues, String) set,
    ) =>
        (text) => cubit.edit(field, (v) => set(v, text));

    const gap = SizedBox(height: KSpacing.s16);
    final error = s.error;

    return ListView(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      children: [
        AppTextField(
          label: l10n.customerNameLabel,
          controller: _name,
          errorText: errorOf(CustomerDraft.nameField),
          textInputAction: TextInputAction.next,
          onChanged: on(CustomerDraft.nameField, (v, t) => v.copyWith(name: t)),
        ),
        gap,
        ChoiceChips<PriceTier>(
          label: l10n.customerTypeLabel,
          options: [
            for (final r in PriceTier.values)
              (value: r, label: l10n.tierGeneric(r)),
          ],
          selected: priceTier,
          errorText: errorOf(CustomerDraft.priceTierField),
          onSelected: (r) => cubit.edit(
            CustomerDraft.priceTierField,
            (v) => v.copyWith(priceTier: r),
          ),
        ),
        gap,
        AppTextField(
          label: l10n.shopNameLabel,
          controller: _shopName,
          textInputAction: TextInputAction.next,
          errorText: errorOf(CustomerDraft.shopNameField),
          onChanged: on(
            CustomerDraft.shopNameField,
            (v, t) => v.copyWith(shopName: t),
          ),
        ),
        gap,
        AppTextField(
          label: l10n.phoneLabel,
          controller: _phone,
          ltr: true,
          hintText: '09xx xxx xxx',
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          errorText: errorOf(CustomerDraft.phoneField),
          onChanged: on(
            CustomerDraft.phoneField,
            (v, t) => v.copyWith(phone: t),
          ),
        ),
        gap,
        AppTextField(
          label: l10n.addressLabel,
          controller: _address,
          textInputAction: TextInputAction.next,
          errorText: errorOf(CustomerDraft.addressField),
          onChanged: on(
            CustomerDraft.addressField,
            (v, t) => v.copyWith(address: t),
          ),
        ),
        gap,
        AppTextField(
          label: l10n.notesLabel,
          controller: _notes,
          maxLines: 4,
          keyboardType: TextInputType.multiline,
          errorText: errorOf(CustomerDraft.notesField),
          onChanged: on(
            CustomerDraft.notesField,
            (v, t) => v.copyWith(notes: t),
          ),
        ),
        const SizedBox(height: KSpacing.s24),
        if (error != null) ...[
          if (error.type == ApiErrorType.network)
            const StatusBanner.offline()
          else if (widget.isEdit && error.type == ApiErrorType.permission)
            StatusBanner(message: l10n.customerEditForbidden)
          else
            StatusBanner(message: l10n.errorMessage(error)),
          const SizedBox(height: KSpacing.s12),
        ],
        AppButton(
          label: widget.isEdit ? l10n.saveChanges : l10n.saveCustomer,
          icon: Icons.check_rounded,
          isLoading: s.submitting,
          onPressed: s.submitting ? null : () => unawaited(cubit.submit()),
        ),
      ],
    );
  }
}
