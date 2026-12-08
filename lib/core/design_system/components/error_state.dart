import 'package:dental_warehouse/core/design_system/components/app_button.dart';
import 'package:dental_warehouse/core/design_system/components/state_layout.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_context.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Shown when loading failed: what happened, and a retry button.
///
/// [ErrorState.offline] is the standard no-connection state.
class ErrorState extends StatelessWidget {
  const new({
    required String this.title,
    required this.onRetry,
    this.message,
    this.icon = Icons.error_outline_rounded,
    this.retryLabel,
    super.key,
  });

  const new offline({required this.onRetry, this.retryLabel, super.key})
    : title = null,
      message = null,
      icon = Icons.wifi_off_rounded;

  /// Null only for [ErrorState.offline], which uses the standard copy.
  final String? title;
  final String? message;
  final IconData icon;

  /// Defaults to "إعادة المحاولة".
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final offline = title == null;
    return Semantics(
      liveRegion: true,
      child: StateLayout(
        icon: icon,
        iconColor: offline ? colors.onWarningTint : colors.onDangerTint,
        iconBackground: offline ? colors.warningTint : colors.dangerTint,
        title: title ?? l10n.offlineTitle,
        message: offline ? l10n.offlineMessage : message,
        action: AppButton(
          label: retryLabel ?? l10n.retry,
          onPressed: onRetry,
          icon: Icons.refresh_rounded,
          variant: AppButtonVariant.dark,
        ),
      ),
    );
  }
}
