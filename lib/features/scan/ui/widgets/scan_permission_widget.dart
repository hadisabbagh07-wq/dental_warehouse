import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/state_layout.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Which camera-permission page to show.
enum ScanPermissionKind { explain, denied, blocked }

/// The camera permission in context (CLAUDE.md §9): why first, then the
/// system prompt; after a refusal, try again or open settings. "بحث
/// بالاسم" is always there, so a worker is never stuck.
class ScanPermissionWidget extends StatelessWidget {
  const new({
    required this.kind,
    required this.onAllow,
    required this.onOpenSettings,
    required this.onSearchByName,
    super.key,
  });

  final ScanPermissionKind kind;
  final VoidCallback onAllow;
  final VoidCallback onOpenSettings;
  final VoidCallback onSearchByName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final (icon, title, message, primary, onPrimary) = switch (kind) {
      ScanPermissionKind.explain => (
        Icons.photo_camera_outlined,
        l10n.cameraExplainTitle,
        l10n.cameraExplainMessage,
        l10n.cameraAllow,
        onAllow,
      ),
      ScanPermissionKind.denied => (
        Icons.no_photography_outlined,
        l10n.cameraDeniedTitle,
        l10n.cameraDeniedMessage,
        l10n.cameraAllow,
        onAllow,
      ),
      ScanPermissionKind.blocked => (
        Icons.no_photography_outlined,
        l10n.cameraBlockedTitle,
        l10n.cameraBlockedMessage,
        l10n.cameraOpenSettings,
        onOpenSettings,
      ),
    };
    final warn = kind != ScanPermissionKind.explain;
    return CenteredScroll(
      child: StateLayout(
        icon: icon,
        iconColor: warn ? colors.onWarningTint : colors.primaryStrong,
        iconBackground: warn ? colors.warningTint : colors.primaryTint,
        title: title,
        message: message,
        action: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppButton(label: primary, onPressed: onPrimary, expand: true),
            const SizedBox(height: KSpacing.s8),
            AppButton(
              label: l10n.scanSearchByName,
              onPressed: onSearchByName,
              variant: AppButtonVariant.secondary,
              icon: Icons.search_rounded,
              expand: true,
            ),
          ],
        ),
      ),
    );
  }
}
