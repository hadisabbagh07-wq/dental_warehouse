import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Asks before a destructive action in a centred dialog. [title] names
/// what is affected ("حذف د. ليلى حداد؟"); [confirmLabel] is the action
/// ("حذف"), shown in the danger style unless [confirmVariant] says
/// otherwise (a final step that is not a delete). Resolves to true only
/// when the user confirms; cancel, back or a tap outside is "no". With no
/// [cancelLabel] there is a single button.
Future<bool> showConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  IconData? confirmIcon = Icons.delete_outline_rounded,
  AppButtonVariant confirmVariant = AppButtonVariant.danger,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      confirmIcon: confirmIcon,
      confirmVariant: confirmVariant,
      onConfirm: () => Navigator.pop(context, true),
      onCancel: () => Navigator.pop(context, false),
    ),
  );
  return confirmed ?? false;
}

/// The dialog of [showConfirmDialog]; public for goldens and the gallery.
class ConfirmDialog extends StatelessWidget {
  const new({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    required this.onCancel,
    this.cancelLabel,
    this.confirmIcon = Icons.delete_outline_rounded,
    this.confirmVariant = AppButtonVariant.danger,
    this.child,
    super.key,
  });

  final String title;
  final String message;
  final String confirmLabel;

  /// Null for a single button: nothing to choose.
  final String? cancelLabel;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  /// Null for no icon (a long label).
  final IconData? confirmIcon;
  final AppButtonVariant confirmVariant;

  /// Under the message, for example an optional reason.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final content = Padding(
      padding: const EdgeInsetsDirectional.all(KSpacing.s24),
      child: _content(context),
    );
    return Dialog(
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(borderRadius: KRadii.heroAll),
      insetPadding: const EdgeInsets.all(KSpacing.s24),
      // A field opens the keyboard: the rest must stay reachable.
      child: child == null ? content : SingleChildScrollView(child: content),
    );
  }

  Widget _content(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: typo.title.copyWith(color: colors.ink)),
        ),
        const SizedBox(height: KSpacing.s12),
        Text(message, style: typo.body.copyWith(color: colors.muted)),
        if (child case final child?) ...[
          const SizedBox(height: KSpacing.s16),
          child,
        ],
        const SizedBox(height: KSpacing.s24),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: confirmLabel,
                icon: confirmIcon,
                variant: confirmVariant,
                expand: true,
                onPressed: onConfirm,
              ),
            ),
            if (cancelLabel case final cancelLabel?) ...[
              const SizedBox(width: KSpacing.s12),
              Expanded(
                child: AppButton(
                  label: cancelLabel,
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: onCancel,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
