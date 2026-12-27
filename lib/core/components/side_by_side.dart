import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// [children] (buttons) in equal shares of one row; one under the other
/// when the phone's text is large, so that no label is cut.
class SideBySide extends StatelessWidget {
  const new({required this.children, super.key});

  final List<Widget> children;

  static const double _stackFrom = 1.15;

  @override
  Widget build(BuildContext context) {
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= _stackFrom;
    return stacked
        ? Column(
            spacing: KSpacing.s8,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          )
        : Row(
            spacing: KSpacing.s8,
            children: [for (final child in children) Expanded(child: child)],
          );
  }
}
