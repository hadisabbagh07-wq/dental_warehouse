import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

enum _PhotoAction { makeMain, earlier, later, remove }

/// One chosen photo on the add-product form. Long-press and drag it onto
/// another to change the order; the menu does the same without dragging.
class ProductPhotoTileWidget extends StatelessWidget {
  const new({
    required this.photo,
    required this.index,
    required this.count,
    required this.size,
    required this.enabled,
    required this.onMove,
    required this.onRemove,
    super.key,
  });

  final PickedPhoto photo;
  final int index;
  final int count;
  final double size;
  final bool enabled;

  /// Moves the photo at the first position to the second.
  final void Function(int from, int to) onMove;
  final VoidCallback onRemove;

  void _run(_PhotoAction action) => switch (action) {
    _PhotoAction.makeMain => onMove(index, 0),
    _PhotoAction.earlier => onMove(index, index - 1),
    _PhotoAction.later => onMove(index, index + 1),
    _PhotoAction.remove => onRemove(),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final image = ClipRRect(
      borderRadius: KRadii.thumbAll,
      child: Image.memory(
        photo.bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      ),
    );
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => enabled && d.data != index,
      onAcceptWithDetails: (d) => onMove(d.data, index),
      builder: (context, hovering, _) => SizedBox.square(
        dimension: size,
        child: Stack(
          children: [
            Semantics(
              label: l10n.productPhotoPreview(index + 1, count),
              image: true,
              child: LongPressDraggable<int>(
                data: index,
                maxSimultaneousDrags: enabled && count > 1 ? 1 : 0,
                feedback: Opacity(opacity: 0.8, child: image),
                childWhenDragging: Opacity(opacity: 0.3, child: image),
                child: image,
              ),
            ),
            if (hovering.isNotEmpty)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: KRadii.thumbAll,
                    border: Border.all(
                      color: colors.primaryStrong,
                      width: KSpacing.s4,
                    ),
                  ),
                ),
              ),
            if (index == 0)
              PositionedDirectional(
                bottom: KSpacing.s4,
                start: KSpacing.s4,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primaryFill,
                      borderRadius: KRadii.pillAll,
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: KSpacing.s8,
                      ),
                      child: Text(
                        l10n.productPhotoMain,
                        style: context.typo.label.copyWith(
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            PositionedDirectional(
              top: 0,
              end: 0,
              child: PopupMenuButton<_PhotoAction>(
                enabled: enabled,
                tooltip: l10n.productPhotoMenu(index + 1),
                onSelected: _run,
                itemBuilder: (_) => [
                  if (index > 0)
                    PopupMenuItem(
                      value: _PhotoAction.makeMain,
                      child: Text(l10n.productPhotoMakeMain),
                    ),
                  if (index > 1)
                    PopupMenuItem(
                      value: _PhotoAction.earlier,
                      child: Text(l10n.productPhotoMoveEarlier),
                    ),
                  if (index < count - 1)
                    PopupMenuItem(
                      value: _PhotoAction.later,
                      child: Text(l10n.productPhotoMoveLater),
                    ),
                  PopupMenuItem(
                    value: _PhotoAction.remove,
                    child: Text(l10n.productPhotoRemove),
                  ),
                ],
                child: SizedBox.square(
                  dimension: KSpacing.minTouchTarget,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.border),
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.all(KSpacing.s4),
                        child: Icon(
                          Icons.more_vert_rounded,
                          size: KSpacing.s20,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
