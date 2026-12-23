import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/responsive.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_gallery_widget.dart';
import 'package:material_ui/material_ui.dart';

/// The top of the details page: the product photo (or its initials on the
/// category tint when there is none or it fails to load), the name, and
/// the manufacturer and category ("أدوية › مضادات حيوية"). With two or more
/// photos a gallery takes the full width above the name.
class ProductDetailsHeaderWidget extends StatelessWidget {
  const new({required this.product, super.key});

  final ProductModel product;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final category = product.category;
    final path = [?category.parent?.name, category.name].join(' › ');
    final meta = [?product.manufacturer, path].join(' · ');
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            product.name,
            style: typo.title.copyWith(color: colors.ink),
          ),
        ),
        const SizedBox(height: KSpacing.s4),
        Text(meta, style: typo.label.copyWith(color: colors.muted)),
      ],
    );
    final thumb = context.widthPercent(28);
    final photos = product.photoUrls;
    if (photos.length > 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProductGalleryWidget(urls: photos),
          const SizedBox(height: KSpacing.s16),
          title,
        ],
      );
    }
    final image = photos.firstOrNull;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: thumb,
          child: Column(
            children: [
              ProductThumb(
                name: product.name,
                tintIndex: category.id,
                size: thumb,
                image: ProductThumb.imageFor(image),
              ),
              if (image == null) ...[
                const SizedBox(height: KSpacing.s4),
                Text(
                  context.l10n.noPhoto,
                  textAlign: TextAlign.center,
                  style: typo.label.copyWith(color: colors.muted),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: KSpacing.s16),
        Expanded(child: title),
      ],
    );
  }
}
