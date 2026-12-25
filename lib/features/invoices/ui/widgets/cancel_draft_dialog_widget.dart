import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Asks before the open draft is cancelled, with an optional reason.
/// Resolves to null when the seller keeps the invoice; otherwise to the
/// reason, null inside the record when none was typed.
Future<({String? reason})?> showCancelDraftDialog(BuildContext context) =>
    showDialog<({String? reason})>(
      context: context,
      builder: (_) => const CancelDraftDialogWidget(),
    );

/// The dialog of [showCancelDraftDialog].
class CancelDraftDialogWidget extends StatefulWidget {
  const new({super.key});

  @override
  State<CancelDraftDialogWidget> createState() =>
      _CancelDraftDialogWidgetState();
}

class _CancelDraftDialogWidgetState extends State<CancelDraftDialogWidget> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final text = _reason.text.trim();
    Navigator.pop(context, (reason: text.isEmpty ? null : text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ConfirmDialog(
      title: l10n.discardSaleTitle,
      message: l10n.discardSaleMessage,
      confirmLabel: l10n.discardSaleConfirm,
      cancelLabel: l10n.keepSale,
      // The label needs the whole button.
      confirmIcon: null,
      onConfirm: _confirm,
      onCancel: () => Navigator.pop(context),
      child: AppTextField(
        label: l10n.cancelReasonOptional,
        controller: _reason,
        maxLines: 3,
      ),
    );
  }
}
