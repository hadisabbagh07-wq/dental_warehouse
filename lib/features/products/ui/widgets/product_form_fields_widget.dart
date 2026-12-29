import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_form_units_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_photo_field_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_prices_fields_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/recognition_texts_fields_widget.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The "إضافة منتج" fields: name, category (main, then an optional
/// subcategory), the prices, then optional details. Field errors (local
/// codes or the server's messages) show under their fields.
class ProductFormFieldsWidget extends StatefulWidget {
  const new({required this.state, super.key});

  final ProductFormEditing state;

  @override
  State<ProductFormFieldsWidget> createState() => _ProductFormFieldsState();
}

class _ProductFormFieldsState extends State<ProductFormFieldsWidget> {
  late final ProductFormValues _start = widget.state.values;
  late final _name = TextEditingController(text: _start.name);
  late final _code = TextEditingController(text: _start.productCode);
  late final _barcode = TextEditingController(text: _start.barcode);
  late final _maker = TextEditingController(text: _start.manufacturer);
  late final _stock = TextEditingController(text: _start.initialStock);
  late final _alert = TextEditingController(text: _start.minStockAlert);
  late final _notes = TextEditingController(text: _start.description);

  /// Finds the barcode field to scroll to.
  final GlobalKey _barcodeKey = GlobalKey();

  /// The save was refused because of the barcode.
  static bool _barcodeRefused(ProductFormState before, ProductFormState now) =>
      before is ProductFormEditing &&
      before.submitting &&
      now is ProductFormEditing &&
      now.fieldErrors[ProductDraft.barcodeField]?.firstOrNull ==
          ProductDraftError.barcodeTaken;

  /// The field is above the save button: a refused barcode scrolls to it,
  /// so it is clear why nothing was saved.
  void _showBarcode() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final field = _barcodeKey.currentContext;
      if (field == null) return;
      Scrollable.ensureVisible(
        field,
        alignment: .2,
        duration: MediaQuery.disableAnimationsOf(field)
            ? Duration.zero
            : Durations.medium2,
      ).ignore();
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _code, _barcode, _maker, _stock, _alert, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The camera reads the barcode into the field, which can still be
  /// typed by hand.
  Future<void> _scanBarcode() async {
    final cubit = context.read<ProductFormCubit>();
    FocusManager.instance.primaryFocus?.unfocus();
    final outcome = await context.pushNamed<ScanOutcomeModel>(
      Routes.scanName,
      extra: const ScanRequestModel.barcode(),
    );
    final code = outcome?.code;
    if (code == null || !mounted) return;
    _barcode.text = code;
    cubit.edit(ProductDraft.barcodeField, (v) => v.copyWith(barcode: code));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<ProductFormCubit>();
    final s = widget.state;
    final idle = !s.submitting;
    final chosen = s.chosen;
    String? errorOf(String field) => switch (s.fieldErrors[field]) {
      [ProductDraftError.barcodeTaken, ...] => l10n.barcodeTaken(
        s.barcodeOwner ?? '',
      ),
      [final first, ...] => l10n.fieldError(first),
      _ => null,
    };
    ValueChanged<String> on(
      String field,
      ProductFormValues Function(ProductFormValues, String) set,
    ) =>
        (text) => cubit.edit(field, (v) => set(v, text));
    Widget text(
      String field,
      String label,
      TextEditingController controller,
      ProductFormValues Function(ProductFormValues, String) set, {
      bool ltr = false,
      bool count = false,
      String? hint,
      int maxLines = 1,
      Widget? action,
      Key? key,
    }) => AppTextField(
      key: key,
      label: label,
      controller: controller,
      ltr: ltr || count,
      hintText: hint,
      maxLines: maxLines,
      enabled: idle,
      tabularFigures: count,
      keyboardType: count
          ? TextInputType.number
          : maxLines > 1
          ? TextInputType.multiline
          : null,
      textInputAction: maxLines > 1 ? null : TextInputAction.next,
      errorText: errorOf(field),
      action: action,
      onChanged: on(field, set),
    );

    const gap = SizedBox(height: KSpacing.s16);
    final error = s.error;
    final baseUnit = s.unitOptions
        ?.where((u) => u.id == s.values.units.base)
        .firstOrNull
        ?.name;
    final subs = chosen?.main.subcategories ?? const [];

    // Not a lazy list: every field stays built, so a page can scroll to one.
    final form = SingleChildScrollView(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          text(
            ProductDraft.nameField,
            l10n.productNameLabel,
            _name,
            (v, t) => v.copyWith(name: t),
          ),
          gap,
          ChoiceChips<int>(
            label: l10n.productCategoryLabel,
            options: [
              for (final c in s.categories) (value: c.id, label: c.name),
            ],
            selected: chosen?.main.id,
            errorText: errorOf(ProductDraft.categoryField),
            onSelected: (id) => cubit.edit(
              ProductDraft.categoryField,
              (v) => v.copyWith(categoryId: id),
            ),
          ),
          if (subs.isNotEmpty) ...[
            gap,
            ChoiceChips<int>(
              label: l10n.productSubcategoryLabel,
              options: [
                for (final c in subs)
                  if (c.isActive) (value: c.id, label: c.name),
              ],
              selected: chosen?.sub?.id,
              // Tapping the chosen subcategory again goes back to the main
              // category.
              onSelected: (id) => cubit.edit(
                ProductDraft.categoryField,
                (v) => v.copyWith(
                  categoryId: id == chosen?.sub?.id ? chosen?.main.id : id,
                ),
              ),
            ),
          ],
          const SizedBox(height: KSpacing.s8),
          SectionHeader(title: l10n.productPricesSection),
          ProductPricesFieldsWidget(state: s),
          const SizedBox(height: KSpacing.s8),
          SectionHeader(title: l10n.unitsSection),
          ProductFormUnitsWidget(state: s),
          const SizedBox(height: KSpacing.s8),
          SectionHeader(title: l10n.productDetailsSection),
          text(
            ProductDraft.productCodeField,
            l10n.productCodeLabel,
            _code,
            (v, t) => v.copyWith(productCode: t),
            ltr: true,
            hint: l10n.productCodeHint,
          ),
          gap,
          text(
            ProductDraft.barcodeField,
            l10n.productBarcodeLabel,
            _barcode,
            (v, t) => v.copyWith(barcode: t),
            ltr: true,
            key: _barcodeKey,
            action: IconButton(
              tooltip: l10n.scanBarcodeAction,
              icon: Icon(
                Icons.qr_code_scanner_rounded,
                color: idle
                    ? context.colors.primaryStrong
                    : context.colors.muted,
              ),
              onPressed: idle ? () => unawaited(_scanBarcode()) : null,
            ),
          ),
          gap,
          text(
            ProductDraft.manufacturerField,
            l10n.productManufacturerLabel,
            _maker,
            (v, t) => v.copyWith(manufacturer: t),
          ),
          gap,
          text(
            ProductDraft.initialStockField,
            l10n.itemInUnit(l10n.initialStockLabel, baseUnit),
            _stock,
            (v, t) => v.copyWith(initialStock: t),
            count: true,
          ),
          gap,
          text(
            ProductDraft.minStockAlertField,
            l10n.minStockAlertLabel,
            _alert,
            (v, t) => v.copyWith(minStockAlert: t),
            count: true,
          ),
          gap,
          ProductPhotoFieldWidget(state: s),
          const SizedBox(height: KSpacing.s8),
          SectionHeader(title: l10n.recognitionTextsSection),
          RecognitionTextsFieldsWidget(
            initial: _start.recognitionTexts,
            enabled: idle,
            onChanged: cubit.setRecognitionTexts,
            errorText: switch (RecognitionTexts.errorIn(s.fieldErrors)) {
              final error? => l10n.fieldError(error),
              null => null,
            },
          ),
          gap,
          text(
            ProductDraft.descriptionField,
            l10n.productDescriptionLabel,
            _notes,
            (v, t) => v.copyWith(description: t),
            maxLines: 3,
          ),
          const SizedBox(height: KSpacing.s24),
          if (error != null) ...[
            if (error.type == ApiErrorType.network)
              const StatusBanner.offline()
            else
              StatusBanner(message: l10n.errorMessage(error)),
            const SizedBox(height: KSpacing.s12),
          ],
          AppButton(
            label: l10n.saveProduct,
            icon: Icons.check_rounded,
            isLoading: s.submitting,
            onPressed: idle ? () => unawaited(cubit.submit()) : null,
          ),
        ],
      ),
    );
    return BlocListener<ProductFormCubit, ProductFormState>(
      listenWhen: _barcodeRefused,
      listener: (_, _) => _showBarcode(),
      child: form,
    );
  }
}
