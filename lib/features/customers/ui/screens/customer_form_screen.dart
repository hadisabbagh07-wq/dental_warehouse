import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/confirm_sheet.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/customers/providers/customer_form/customer_form_cubit.dart';
import 'package:dental_warehouse/features/customers/providers/customer_form/customer_form_state.dart';
import 'package:dental_warehouse/features/customers/ui/widgets/customer_type_badge_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Add ([id] null) or edit a customer. The credit limit fields appear only
/// with `editCreditLimit`. Leaving with unsaved changes asks first.
class CustomerFormScreen extends StatelessWidget {
  const new({this.id, super.key});

  final CustomerId? id;

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionCubit>().state.user;
    final canEditLimit = user?.can(Permission.editCreditLimit) ?? false;
    return BlocProvider(
      create: (_) {
        final cubit = sl<CustomerFormCubit>(
          param1: (id: id, canEditCreditLimit: canEditLimit),
        );
        unawaited(cubit.load());
        return cubit;
      },
      child: BlocListener<CustomerFormCubit, CustomerFormState>(
        listenWhen: (_, s) => s is CustomerFormSaved,
        listener: (context, s) => context.canPop()
            ? context.pop((s as CustomerFormSaved).customer)
            : context.goNamed(Routes.customersName),
        child: _FormView(isEdit: id != null, canEditLimit: canEditLimit),
      ),
    );
  }
}

class _FormView extends StatelessWidget {
  const new({required this.isEdit, required this.canEditLimit});

  final bool isEdit;
  final bool canEditLimit;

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
      final CustomerFormEditing s => _Fields(
        state: s,
        isEdit: isEdit,
        canEditLimit: canEditLimit,
      ),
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
  const new({
    required this.state,
    required this.isEdit,
    required this.canEditLimit,
  });

  final CustomerFormEditing state;
  final bool isEdit;
  final bool canEditLimit;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  late final CustomerFormValues _start = widget.state.values;
  late final _name = TextEditingController(text: _start.name);
  late final _phone = TextEditingController(text: _start.phone);
  late final _phone2 = TextEditingController(text: _start.phone2);
  late final _address = TextEditingController(text: _start.address);
  late final _organization = TextEditingController(text: _start.organization);
  late final _notes = TextEditingController(text: _start.notes);
  late final _usd = TextEditingController(text: _start.creditUsd);
  late final _syp = TextEditingController(text: _start.creditSyp);

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _phone2,
      _address,
      _organization,
      _notes,
      _usd,
      _syp,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<CustomerFormCubit>();
    final s = widget.state;
    final type = s.values.type;
    String? errorOf(String field) => switch (s.fieldErrors[field]) {
      [final first, ...] => l10n.fieldError(first),
      _ => null,
    };
    ValueChanged<String> on(
      String field,
      CustomerFormValues Function(CustomerFormValues, String) set,
    ) =>
        (text) => cubit.edit(field, (v) => set(v, text));

    final organizationLabel = switch (type) {
      CustomerType.clinic || CustomerType.dentist => l10n.clinicNameLabel,
      CustomerType.student => l10n.universityNameLabel,
      CustomerType.other || null => l10n.organizationLabel,
    };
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
        ChoiceChips<CustomerType>(
          label: l10n.customerTypeLabel,
          options: [
            for (final t in CustomerType.values)
              (value: t, label: l10n.customerType(t)),
          ],
          selected: type,
          errorText: errorOf(CustomerDraft.typeField),
          onSelected: (t) =>
              cubit.edit(CustomerDraft.typeField, (v) => v.copyWith(type: t)),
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
          label: l10n.phone2Label,
          controller: _phone2,
          ltr: true,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          errorText: errorOf(CustomerDraft.phone2Field),
          onChanged: on(
            CustomerDraft.phone2Field,
            (v, t) => v.copyWith(phone2: t),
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
          label: organizationLabel,
          controller: _organization,
          textInputAction: TextInputAction.next,
          errorText: errorOf(CustomerDraft.organizationField),
          onChanged: on(
            CustomerDraft.organizationField,
            (v, t) => v.copyWith(organization: t),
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
        if (widget.canEditLimit) ...[
          const SizedBox(height: KSpacing.s24),
          Semantics(
            header: true,
            child: Text(
              l10n.creditLimitSection,
              style: context.typo.title.copyWith(color: context.colors.ink),
            ),
          ),
          const SizedBox(height: KSpacing.s4),
          Text(
            l10n.creditLimitHint,
            style: context.typo.label.copyWith(color: context.colors.muted),
          ),
          gap,
          MoneyField(
            label: l10n.creditLimitUsdLabel,
            currency: Currency.usd,
            controller: _usd,
            textInputAction: TextInputAction.next,
            errorText: errorOf(CreditLimit.usdField),
            onChanged: on(
              CreditLimit.usdField,
              (v, t) => v.copyWith(creditUsd: t),
            ),
          ),
          gap,
          MoneyField(
            label: l10n.creditLimitSypLabel,
            currency: Currency.syp,
            controller: _syp,
            errorText: errorOf(CreditLimit.sypField),
            onChanged: on(
              CreditLimit.sypField,
              (v, t) => v.copyWith(creditSyp: t),
            ),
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
          label: widget.isEdit ? l10n.saveChanges : l10n.saveCustomer,
          icon: Icons.check_rounded,
          isLoading: s.submitting,
          onPressed: s.submitting ? null : () => unawaited(cubit.submit()),
        ),
      ],
    );
  }
}
