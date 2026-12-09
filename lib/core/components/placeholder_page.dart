import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// A page whose real content comes in a later phase: a title bar and an
/// [EmptyState] that says what will be here. [inShell] keeps space for
/// the floating pill nav.
class PlaceholderPage extends StatelessWidget {
  const new({
    required this.title,
    required this.icon,
    required this.emptyTitle,
    required this.emptyMessage,
    this.inShell = true,
    super.key,
  });

  final String title;
  final IconData icon;
  final String emptyTitle;
  final String emptyMessage;
  final bool inShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: EdgeInsetsDirectional.only(
            bottom: inShell ? KSpacing.bottomNavClearance : KSpacing.s24,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: inShell
                  ? (constraints.maxHeight - KSpacing.bottomNavClearance).clamp(
                      0,
                      double.infinity,
                    )
                  : constraints.maxHeight,
            ),
            child: Center(
              child: EmptyState(
                icon: icon,
                title: emptyTitle,
                message: emptyMessage,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
