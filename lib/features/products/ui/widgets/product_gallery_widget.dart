import 'package:dental_warehouse/core/components/product_thumb.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

/// The photos of a product with two or more: swipe between them, with dots
/// and a "1/4" counter.
class ProductGalleryWidget extends StatefulWidget {
  const new({required this.urls, super.key});

  /// The main photo first.
  final List<String> urls;

  @override
  State<ProductGalleryWidget> createState() => _ProductGalleryWidgetState();
}

class _ProductGalleryWidgetState extends State<ProductGalleryWidget> {
  static const double _ratio = 4 / 3;

  int _current = 0;

  /// Kept, so swiping never loads a photo again.
  late List<ImageProvider?> _images = _load();

  List<ImageProvider?> _load() => [
    for (final url in widget.urls) ProductThumb.imageFor(url),
  ];

  @override
  void didUpdateWidget(ProductGalleryWidget old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.urls, widget.urls)) {
      _images = _load();
      _current = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final count = widget.urls.length;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: _ratio,
          child: ClipRRect(
            borderRadius: KRadii.cardAll,
            child: ColoredBox(
              color: colors.surfaceAlt,
              child: Stack(
                children: [
                  PageView.builder(
                    key: ValueKey(widget.urls.first),
                    itemCount: count,
                    onPageChanged: (i) => setState(() => _current = i),
                    itemBuilder: (_, i) => Semantics(
                      label: l10n.productPhotoPreview(i + 1, count),
                      image: true,
                      child: _Photo(image: _images[i]),
                    ),
                  ),
                  PositionedDirectional(
                    top: KSpacing.s8,
                    end: KSpacing.s8,
                    child: ExcludeSemantics(
                      child: _Counter(
                        l10n.productPhotoCounter(_current + 1, count),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: KSpacing.s8),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: KSpacing.s4,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == _current
                          ? colors.primaryStrong
                          : colors.border,
                    ),
                    child: const SizedBox.square(dimension: KSpacing.s8),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Photo extends StatelessWidget {
  const new({required this.image});

  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final missing = Icon(
      Icons.broken_image_outlined,
      size: KSpacing.s32,
      color: context.colors.muted,
    );
    final image = this.image;
    return image == null
        ? missing
        : Image(
            image: image,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => missing,
          );
  }
}

class _Counter extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.navBackground,
      borderRadius: KRadii.pillAll,
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: KSpacing.s8,
        vertical: KSpacing.s4,
      ),
      child: Text(
        text,
        textDirection: TextDirection.ltr,
        style: context.typo.label.copyWith(color: context.colors.navForeground),
      ),
    ),
  );
}
