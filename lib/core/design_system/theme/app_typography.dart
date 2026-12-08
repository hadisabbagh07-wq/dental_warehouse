import 'package:dental_warehouse/core/design_system/tokens/app_typography_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Named text styles in IBM Plex Sans Arabic. Arabic needs taller lines
/// than Latin, so heights are about 1.4 to 1.6.
@immutable
class AppTypography extends ThemeExtension<AppTypography> {
  const new({
    required this.display,
    required this.headline,
    required this.title,
    required this.body,
    required this.bodyStrong,
    required this.label,
    required this.caption,
    required this.price,
    required this.priceLarge,
    required this.priceSmall,
  });

  factory withColors({required Color ink, required Color muted}) {
    TextStyle s(double size, double height, FontWeight weight, Color color) =>
        TextStyle(
          fontFamily: AppFonts.family,
          fontSize: size,
          height: height / size,
          fontWeight: weight,
          color: color,
        );
    const tabular = [FontFeature.tabularFigures()];
    return AppTypography(
      display: s(28, 40, FontWeight.w700, ink),
      headline: s(22, 32, FontWeight.w700, ink),
      title: s(17, 26, FontWeight.w600, ink),
      body: s(15, 24, FontWeight.w400, ink),
      bodyStrong: s(15, 24, FontWeight.w600, ink),
      label: s(14, 20, FontWeight.w500, ink),
      caption: s(12, 18, FontWeight.w400, muted),
      price: s(16, 24, FontWeight.w700, ink).copyWith(fontFeatures: tabular),
      priceLarge: s(
        28,
        40,
        FontWeight.w700,
        ink,
      ).copyWith(fontFeatures: tabular),
      priceSmall: s(
        13,
        20,
        FontWeight.w500,
        muted,
      ).copyWith(fontFeatures: tabular),
    );
  }

  final TextStyle display;
  final TextStyle headline;
  final TextStyle title;
  final TextStyle body;
  final TextStyle bodyStrong;
  final TextStyle label;
  final TextStyle caption;

  /// Prices use tabular figures so columns of numbers line up.
  final TextStyle price;
  final TextStyle priceLarge;
  final TextStyle priceSmall;

  @override
  AppTypography copyWith() => this;

  @override
  AppTypography lerp(covariant AppTypography? other, double t) {
    if (other == null) return this;
    TextStyle l(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return AppTypography(
      display: l(display, other.display),
      headline: l(headline, other.headline),
      title: l(title, other.title),
      body: l(body, other.body),
      bodyStrong: l(bodyStrong, other.bodyStrong),
      label: l(label, other.label),
      caption: l(caption, other.caption),
      price: l(price, other.price),
      priceLarge: l(priceLarge, other.priceLarge),
      priceSmall: l(priceSmall, other.priceSmall),
    );
  }
}
