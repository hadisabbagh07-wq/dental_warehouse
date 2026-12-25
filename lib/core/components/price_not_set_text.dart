import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// "غير محدد", where a price the product does not have yet would be. The
/// server sends such a price as 0; the app never shows that 0.
class PriceNotSetText extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => Text(
    context.l10n.priceNotSet,
    style: context.typo.bodyStrong.copyWith(color: context.colors.muted),
  );
}
