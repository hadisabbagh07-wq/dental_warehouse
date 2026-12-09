import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Asks before a destructive or lossy action. [confirmLabel] names what
/// happens (for example "حذف «عيادة الشفاء»"). Resolves to true only when
/// the user confirms; closing the sheet any other way is "no".
Future<bool> showConfirmSheet({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  IconData? confirmIcon,
}) async {
  final confirmed = await showAppBottomSheet<bool>(
    context: context,
    title: title,
    child: ConfirmSheetMessage(message: message),
    actions: [
      Builder(
        builder: (context) => AppButton(
          label: confirmLabel,
          icon: confirmIcon,
          variant: AppButtonVariant.dark,
          onPressed: () => Navigator.pop(context, true),
        ),
      ),
      Builder(
        builder: (context) => AppButton(
          label: cancelLabel,
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
    ],
  );
  return confirmed ?? false;
}

/// The message of a confirm sheet.
class ConfirmSheetMessage extends StatelessWidget {
  const new({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Text(
    message,
    style: context.typo.body.copyWith(color: context.colors.ink),
  );
}
