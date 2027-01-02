import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_receipt.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/theme.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// The paper a receipt is on: white with dark text, also when the app is
/// dark, because that is how it prints. On screen it is as wide as an
/// 80 mm roll; the printer image leaves out the frame ([framed]) and sets
/// its own width.
class ReceiptPaperWidget extends StatelessWidget {
  const new({required this.child, this.framed = true, super.key});

  final Widget child;
  final bool framed;

  static final ThemeData _light = AppTheme.light();

  @override
  Widget build(BuildContext context) => Theme(
    data: _light,
    child: Builder(
      builder: (context) => Container(
        width: framed ? KSpacing.receiptWidth : null,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: KReceipt.side,
          vertical: KReceipt.gap,
        ),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: framed ? KRadii.cardAll : null,
        ),
        // In front, so the frame takes no room and lines break as printed.
        foregroundDecoration: framed
            ? BoxDecoration(
                borderRadius: KRadii.cardAll,
                border: Border.all(color: context.colors.border),
              )
            : null,
        child: DefaultTextStyle(
          style: KReceipt.body.copyWith(color: context.colors.ink),
          child: child,
        ),
      ),
    ),
  );
}
