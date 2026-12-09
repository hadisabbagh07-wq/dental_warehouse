import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// A titled card of label / value lines on the details page.
class InfoCardWidget extends StatelessWidget {
  const new({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: context.typo.bodyStrong.copyWith(color: colors.ink),
            ),
          ),
          for (final child in children) ...[
            const SizedBox(height: KSpacing.s12),
            child,
          ],
        ],
      ),
    );
  }
}

/// One label / value line. [ltr] for phones and amounts.
class InfoLineWidget extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    this.ltr = false,
    super.key,
  });

  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: typo.label.copyWith(color: colors.muted)),
          const SizedBox(height: KSpacing.s4),
          Text(
            value,
            textDirection: ltr ? TextDirection.ltr : null,
            style: typo.body.copyWith(
              color: colors.ink,
              fontFeatures: ltr ? const [FontFeature.tabularFigures()] : null,
            ),
          ),
        ],
      ),
    );
  }
}
