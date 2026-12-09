import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/responsive.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:material_ui/material_ui.dart';

/// The top of the details page: the photo placeholder on the category
/// tint (photos come later), the name, and the brand and category.
class ProductDetailsHeaderWidget extends StatelessWidget {
  const new({
    required this.product,
    required this.category,
    required this.brand,
    super.key,
  });

  final ProductModel product;
  final CategoryModel? category;
  final BrandModel? brand;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final meta = [?brand?.name, ?category?.name].join(' · ');
    final thumb = context.widthPercent(28);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: thumb,
          child: Column(
            children: [
              ProductThumb(
                name: product.name,
                tintIndex: category?.tintIndex ?? 0,
                size: thumb,
              ),
              const SizedBox(height: KSpacing.s4),
              Text(
                context.l10n.noPhotoYet,
                textAlign: TextAlign.center,
                style: typo.label.copyWith(color: colors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: KSpacing.s16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  product.name,
                  style: typo.title.copyWith(color: colors.ink),
                ),
              ),
              if (meta.isNotEmpty) ...[
                const SizedBox(height: KSpacing.s4),
                Text(meta, style: typo.label.copyWith(color: colors.muted)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
