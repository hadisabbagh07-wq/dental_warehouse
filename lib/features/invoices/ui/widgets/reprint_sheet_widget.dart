import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// "إعادة الطباعة": one copy or two. Null when closed without choosing.
Future<int?> showReprintSheet(BuildContext context) => showAppSheet<int>(
  context: context,
  builder: (_) => const ReprintSheetWidget(),
);

class ReprintSheetWidget extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppBottomSheet(
      title: l10n.reprintReceipt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(
            label: l10n.printReceipt(1),
            icon: Icons.print_outlined,
            expand: true,
            onPressed: () => Navigator.pop(context, 1),
          ),
          const SizedBox(height: KSpacing.s8),
          AppButton(
            label: l10n.printReceipt(2),
            icon: Icons.print_outlined,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => Navigator.pop(context, 2),
          ),
          const SizedBox(height: KSpacing.s16),
        ],
      ),
    );
  }
}
