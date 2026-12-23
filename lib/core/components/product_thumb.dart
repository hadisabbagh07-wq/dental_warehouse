import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Square product picture, or the product's initials on its category tint
/// when there is no image (or it fails to load). Decorative for screen
/// readers: the card next to it reads the name.
class ProductThumb extends StatelessWidget {
  const new({
    required this.name,
    required this.tintIndex,
    this.image,
    this.size = 56,
    super.key,
  });

  final String name;

  /// Category tint, wrapped into the five tints of the theme.
  final int tintIndex;
  final ImageProvider? image;
  final double size;

  /// The first letter of up to two words. Words that start with a digit or
  /// a symbol ("500", "(16") are skipped, so "باراسيتامول 500 ملغ" gives
  /// "بم", not "ب5".
  static String initialsOf(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && _letter.hasMatch(w));
    return words.take(2).map((w) => String.fromCharCode(w.runes.first)).join();
  }

  static final _letter = RegExp(r'^\p{L}', unicode: true);

  /// The product's `image_url` as an image, or `null` (initials on the
  /// tint) when it is missing or blank. A URL that fails to load also
  /// falls back to the initials. A `data:` URL (the photos of the fake
  /// server) is read in place.
  static ImageProvider? imageFor(String? url) {
    final trimmed = url?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('data:image/')) {
      return MemoryImage(UriData.parse(trimmed).contentAsBytes());
    }
    return NetworkImage(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final tints = context.colors.categoryTints;
    final tint = tints[tintIndex % tints.length];
    final initials = Center(
      child: Text(
        initialsOf(name),
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: context.typo.headline.copyWith(
          color: tint.foreground,
          fontSize: size * 0.38,
          height: 1,
        ),
      ),
    );
    final img = image;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: KRadii.thumbAll,
        child: ColoredBox(
          color: tint.background,
          child: SizedBox.square(
            dimension: size,
            child: img == null
                ? initials
                : Image(
                    image: img,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => initials,
                  ),
          ),
        ),
      ),
    );
  }
}
