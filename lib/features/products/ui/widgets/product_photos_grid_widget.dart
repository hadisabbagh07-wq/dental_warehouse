import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_photo_tile_widget.dart';
import 'package:material_ui/material_ui.dart';

/// Photos in order, three in a row, the first marked "الرئيسية".
class ProductPhotosGridWidget extends StatelessWidget {
  const new({
    required this.images,
    required this.enabled,
    required this.onMove,
    required this.onRemove,
    super.key,
  });

  final List<ImageProvider?> images;
  final bool enabled;

  /// Moves the photo at the first position to the second.
  final void Function(int from, int to) onMove;
  final ValueChanged<int> onRemove;

  static const _columns = 3;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gaps = KSpacing.s8 * (_columns - 1);
      final size = ((box.maxWidth - gaps) / _columns).floorToDouble();
      return Wrap(
        spacing: KSpacing.s8,
        runSpacing: KSpacing.s8,
        children: [
          for (final (i, image) in images.indexed)
            ProductPhotoTileWidget(
              image: image,
              index: i,
              count: images.length,
              size: size,
              enabled: enabled,
              onMove: onMove,
              onRemove: () => onRemove(i),
            ),
        ],
      );
    },
  );
}
