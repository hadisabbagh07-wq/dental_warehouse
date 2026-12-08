import 'package:dental_warehouse/core/design_system/components/app_button.dart';
import 'package:dental_warehouse/core/design_system/components/state_layout.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Shown when there is nothing to list. [message] tells the user what to
/// do next; [actionLabel] names the action exactly.
class EmptyState extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return StateLayout(
      icon: icon,
      iconColor: context.colors.primaryStrong,
      iconBackground: context.colors.primaryTint,
      title: title,
      message: message,
      action: actionLabel == null
          ? null
          : AppButton(
              label: actionLabel!,
              onPressed: onAction,
              variant: AppButtonVariant.secondary,
            ),
    );
  }
}
