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
/// بالاسم" (or typing the barcode, for a barcode field) is always there,
/// so nobody is stuck.
class ScanPermissionWidget extends StatelessWidget {
  const new({
    required this.kind,
    required this.onAllow,
    required this.onOpenSettings,
    required VoidCallback onSearchByName,
    this._fromList = false,
    super.key,
  }) : _onOther = onSearchByName,
       _barcode = false;

  /// Opened from a barcode field: the reason is reading the barcode, and
  /// the other way is typing it.
  const new barcode({
    required this.kind,
    required this.onAllow,
    required this.onOpenSettings,
    required VoidCallback onTypeBarcode,
    super.key,
  }) : _onOther = onTypeBarcode,
       _barcode = true,
       _fromList = false;

  final ScanPermissionKind kind;
  final VoidCallback onAllow;
  final VoidCallback onOpenSettings;
  final VoidCallback _onOther;
  final bool _barcode;

  /// Opened from a return: the other way is its list of lines.
  final bool _fromList;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final (icon, title, message, primary, onPrimary) = switch (kind) {
      ScanPermissionKind.explain => (
        Icons.photo_camera_outlined,
        l10n.cameraExplainTitle,
        _barcode ? l10n.cameraExplainBarcode : l10n.cameraExplainMessage,
        l10n.cameraAllow,
        onAllow,
      ),
      ScanPermissionKind.denied => (
        Icons.no_photography_outlined,
        l10n.cameraDeniedTitle,
        _barcode ? l10n.cameraDeniedBarcode : l10n.cameraDeniedMessage,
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
              label: _barcode
                  ? l10n.barcodeTypeByHand
                  : _fromList
                  ? l10n.scanPickFromInvoice
                  : l10n.scanSearchByName,
              onPressed: _onOther,
              variant: AppButtonVariant.secondary,
              icon: _barcode
                  ? Icons.keyboard_rounded
                  : _fromList
                  ? Icons.list_rounded
                  : Icons.search_rounded,
              expand: true,
            ),
          ],
        ),
      ),
    );
  }
}
