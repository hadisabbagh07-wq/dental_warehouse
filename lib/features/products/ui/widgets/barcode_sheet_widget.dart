import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/products/providers/barcode_edit/barcode_edit_cubit.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What the barcode sheet saved.
typedef BarcodeSaved = ({ProductModel product, bool deleted});

/// Sets, changes or removes the barcode of [product], or of its [unit].
/// Null when closed without saving.
Future<BarcodeSaved?> showBarcodeSheet(
  BuildContext context,
  ProductModel product, {
  ProductUnitModel? unit,
}) => showAppSheet<BarcodeSaved>(
  context: context,
  builder: (_) => BlocProvider(
    create: (_) => sl<BarcodeEditCubit>(param1: product, param2: unit),
    child: const BarcodeSheetWidget(),
  ),
);

/// Type the barcode or read it with the camera (the add-product scanner).
class BarcodeSheetWidget extends StatefulWidget {
  const new({super.key});

  @override
  State<BarcodeSheetWidget> createState() => _BarcodeSheetWidgetState();
}

class _BarcodeSheetWidgetState extends State<BarcodeSheetWidget> {
  late final BarcodeEditCubit _cubit = context.read<BarcodeEditCubit>();
  late final _barcode = TextEditingController(text: _cubit.current);

  /// The last request removed the barcode, so the snack bar says so.
  bool _deleted = false;

  @override
  void dispose() {
    _barcode.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final outcome = await context.pushNamed<ScanOutcomeModel>(
      Routes.scanName,
      extra: const ScanRequestModel.barcode(),
    );
    final code = outcome?.code;
    if (code == null || !mounted) return;
    _barcode.text = code;
    _cubit.edited();
  }

  void _save() {
    _deleted = false;
    unawaited(_cubit.save(_barcode.text));
  }

  Future<void> _delete(String current) async {
    final l10n = context.l10n;
    final yes = await showConfirmDialog(
      context: context,
      title: l10n.barcodeDeleteTitle,
      message: l10n.barcodeDeleteMessage(current),
      confirmLabel: l10n.barcodeDelete,
      cancelLabel: l10n.cancel,
      // The label with an icon does not fit beside "إلغاء".
      confirmIcon: null,
    );
    if (!yes || !mounted) return;
    _deleted = true;
    await _cubit.delete();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final current = _cubit.current;
    final unit = _cubit.unit ?? _cubit.product.baseUnit;
    return BlocConsumer<BarcodeEditCubit, BarcodeEditState>(
      listener: (context, state) {
        if (state case BarcodeEditSaved(:final product)) {
          Navigator.of(context).pop((product: product, deleted: _deleted));
        }
      },
      builder: (context, state) {
        final s = state is BarcodeEditEditing
            ? state
            : const BarcodeEditEditing(saving: true);
        return ListenableBuilder(
          listenable: _barcode,
          builder: (context, _) {
            final canSave = !s.saving && _cubit.canSave(_barcode.text);
            return AppBottomSheet(
              title: current == null
                  ? l10n.barcodeSheetAdd
                  : l10n.barcodeSheetEdit,
              actions: [
                AppButton(
                  label: l10n.barcodeSave,
                  expand: true,
                  isLoading: s.saving,
                  onPressed: canSave ? _save : null,
                ),
                if (current != null)
                  AppButton(
                    label: l10n.barcodeDelete,
                    variant: AppButtonVariant.danger,
                    expand: true,
                    onPressed: s.saving
                        ? null
                        : () => unawaited(_delete(current)),
                  ),
              ],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _cubit.product.name,
                    style: context.typo.body.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                  const SizedBox(height: KSpacing.s16),
                  AppTextField(
                    label: unit == null
                        ? l10n.barcodeLabel
                        : l10n.barcodeOfUnit(unit.name),
                    controller: _barcode,
                    ltr: true,
                    tabularFigures: true,
                    enabled: !s.saving,
                    textInputAction: TextInputAction.done,
                    errorText: switch (s) {
                      BarcodeEditEditing(:final owner?) => l10n.barcodeTaken(
                        owner,
                      ),
                      BarcodeEditEditing(:final fieldError?) => l10n.fieldError(
                        fieldError,
                      ),
                      _ => null,
                    },
                    onChanged: (_) => _cubit.edited(),
                    action: IconButton(
                      tooltip: l10n.scanBarcodeAction,
                      icon: Icon(
                        Icons.qr_code_scanner_rounded,
                        color: context.colors.primaryStrong,
                      ),
                      onPressed: s.saving ? null : () => unawaited(_scan()),
                    ),
                  ),
                  if (s.error case final error?) ...[
                    const SizedBox(height: KSpacing.s16),
                    if (error.type == ApiErrorType.network)
                      const StatusBanner.offline()
                    else
                      StatusBanner(message: l10n.errorMessage(error)),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}
