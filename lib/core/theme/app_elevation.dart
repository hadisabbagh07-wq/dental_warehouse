import 'package:dental_warehouse/core/constants/design/k_shadows.dart';
import 'package:material_ui/material_ui.dart';

/// Shadows per theme: soft shadows in light mode, none in dark mode
/// (dark surfaces separate by border and tone instead).
@immutable
class AppElevation extends ThemeExtension<AppElevation> {
  const new({
    required this.card,
    required this.sheet,
    required this.nav,
    required this.hero,
  });

  static const light = AppElevation(
    card: KShadows.card,
    sheet: KShadows.sheet,
    nav: KShadows.nav,
    hero: KShadows.hero,
  );

  static const dark = AppElevation(card: [], sheet: [], nav: [], hero: []);

  final List<BoxShadow> card;
  final List<BoxShadow> sheet;
  final List<BoxShadow> nav;
  final List<BoxShadow> hero;

  @override
  AppElevation copyWith() => this;

  @override
  AppElevation lerp(covariant AppElevation? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}
