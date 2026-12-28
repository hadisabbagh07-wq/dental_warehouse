import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A product code (barcode, SKU), left-to-right with tabular figures, and
/// a copy button. With no [value] it shows [missing] and nothing to copy.
class CodeLineWidget extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.copyLabel,
    this.missing,
    this.edit,
    super.key,
  });

  final String label;
  final String? value;

  /// The copy button's tooltip and screen-reader label.
  final String copyLabel;
  final String? missing;

  /// A button at the end of the line (admin: "إضافة" / "تعديل").
  final Widget? edit;

  Future<void> _copy(BuildContext context, String text) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = context.l10n.copiedToClipboard;
    await Clipboard.setData(ClipboardData(text: text));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(copied)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final code = value;
    return Row(
      children: [
        Expanded(
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: typo.label.copyWith(color: colors.muted)),
                const SizedBox(height: KSpacing.s4),
                if (code != null)
                  Text(
                    code,
                    textDirection: TextDirection.ltr,
                    style: typo.body.copyWith(
                      color: colors.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  )
                else
                  Text(
                    missing ?? '',
                    style: typo.body.copyWith(color: colors.muted),
                  ),
              ],
            ),
          ),
        ),
        if (code != null)
          IconButton(
            tooltip: copyLabel,
            onPressed: () => _copy(context, code),
            icon: const Icon(Icons.copy_rounded),
            color: colors.primaryStrong,
          ),
        ?edit,
      ],
    );
  }
}
