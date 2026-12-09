import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Opens an [AppBottomSheet] as a modal sheet.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required String title,
  required Widget child,
  List<Widget> actions = const [],
}) => showAppSheet<T>(
  context: context,
  builder: (_) => AppBottomSheet(title: title, actions: actions, child: child),
);

/// Opens a modal sheet built by [builder], for sheets whose actions depend
/// on their own state (the builder returns an [AppBottomSheet]).
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // Above the shell's bottom nav, not inside the tab.
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.colors.scrim,
    builder: builder,
  );
}

/// Sheet with a drag handle, a title, a close button, scrollable content
/// and actions pinned at the bottom.
class AppBottomSheet extends StatelessWidget {
  const new({
    required this.title,
    required this.child,
    this.actions = const [],
    super.key,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.sheetTop,
        boxShadow: context.elevation.sheet,
      ),
      padding: EdgeInsetsDirectional.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: KSpacing.s8),
            Center(
              child: Container(
                width: KSpacing.s32 + KSpacing.s8,
                height: KSpacing.s4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: KRadii.pillAll,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                KSpacing.s20,
                KSpacing.s8,
                KSpacing.s8,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: context.typo.title),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    tooltip: context.l10n.closeSheet,
                    icon: Icon(Icons.close_rounded, color: colors.muted),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: KSpacing.s20,
                  vertical: KSpacing.s8,
                ),
                child: child,
              ),
            ),
            if (actions.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  KSpacing.s20,
                  KSpacing.s8,
                  KSpacing.s20,
                  KSpacing.s16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, action) in actions.indexed) ...[
                      if (i > 0) const SizedBox(height: KSpacing.s8),
                      action,
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
