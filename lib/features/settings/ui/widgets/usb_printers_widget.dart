import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/settings/providers/printer_settings/printer_settings_state.dart';
import 'package:material_ui/material_ui.dart';

/// The USB printers to choose from, with the chosen one marked.
class UsbPrintersWidget extends StatelessWidget {
  const new({required this.state, required this.onChosen, super.key});

  final PrinterSettingsState state;
  final ValueChanged<UsbPrinterId> onChosen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.printers == null) {
      return const SkeletonBox(
        height: KSpacing.minTouchTarget + KSpacing.s16,
        borderRadius: KRadii.cardAll,
      );
    }
    final printers = state.listed;
    if (printers.isEmpty) {
      return EmptyState(
        icon: Icons.usb_rounded,
        title: l10n.printerNoneTitle,
        message: l10n.printerNoneMessage,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, printer) in printers.indexed) ...[
          if (index > 0) const SizedBox(height: KSpacing.s8),
          _PrinterRow(
            name: printer.name ?? l10n.printerUsbUnnamed,
            connected: state.isConnected(printer),
            selected: printer == state.settings.usb,
            onTap: () => onChosen(printer),
          ),
        ],
        const SizedBox(height: KSpacing.s8),
        Text(
          l10n.printerPermissionHint,
          style: context.typo.label.copyWith(color: context.colors.muted),
        ),
      ],
    );
  }
}

class _PrinterRow extends StatelessWidget {
  const new({
    required this.name,
    required this.connected,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool connected;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final status = connected ? l10n.printerConnected : l10n.printerNotConnected;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: '$name، $status',
      excludeSemantics: true,
      child: Material(
        color: selected ? colors.primaryTint : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: KRadii.cardAll,
          side: BorderSide(
            color: selected ? colors.primaryStrong : colors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(KSpacing.s12),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: selected ? colors.primaryStrong : colors.muted,
                ),
                const SizedBox(width: KSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: typo.bodyStrong.copyWith(color: colors.ink),
                      ),
                      const SizedBox(height: KSpacing.s4),
                      Text(
                        status,
                        style: typo.label.copyWith(
                          color: connected ? colors.ink : colors.onWarningTint,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
