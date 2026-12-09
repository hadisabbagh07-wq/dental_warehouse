import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Centers a state (empty, error, offline) in the space it has, and
/// scrolls when large text makes it taller. [bottomPadding] keeps it clear
/// of the floating pill nav inside the shell.
class CenteredScroll extends StatelessWidget {
  const new({
    required this.child,
    this.bottomPadding = KSpacing.s24,
    super.key,
  });

  final Widget child;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: EdgeInsetsDirectional.only(
        start: KSpacing.s16,
        end: KSpacing.s16,
        bottom: bottomPadding,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: (constraints.maxHeight - bottomPadding).clamp(
            0,
            double.infinity,
          ),
        ),
        child: Center(child: child),
      ),
    ),
  );
}
