import 'package:dental_warehouse/core/constants/design/k_colors.dart';
import 'package:material_ui/material_ui.dart';

/// A foreground/background pair for a category thumbnail.
@immutable
class CategoryTint {
  const new({required this.foreground, required this.background});

  final Color foreground;
  final Color background;

  CategoryTint lerp(CategoryTint other, double t) => CategoryTint(
    foreground: Color.lerp(foreground, other.foreground, t)!,
    background: Color.lerp(background, other.background, t)!,
  );
}

/// Semantic colours. Components and features read these, never raw values.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const new({
    required this.primary,
    required this.primaryStrong,
    required this.primaryFill,
    required this.onPrimary,
    required this.primaryTint,
    required this.ink,
    required this.muted,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.success,
    required this.successTint,
    required this.onSuccessTint,
    required this.warning,
    required this.warningTint,
    required this.onWarningTint,
    required this.danger,
    required this.dangerTint,
    required this.onDangerTint,
    required this.heroStart,
    required this.heroEnd,
    required this.onHero,
    required this.navBackground,
    required this.navForeground,
    required this.navForegroundMuted,
    required this.darkButton,
    required this.onDarkButton,
    required this.scrim,
    required this.categoryTints,
  });

  /// Accent for icons, the scan button and focus rings.
  final Color primary;

  /// Prices, links and blue text (AA on surfaces in each theme).
  final Color primaryStrong;

  /// Background of filled primary buttons (AA with [onPrimary]).
  final Color primaryFill;
  final Color onPrimary;
  final Color primaryTint;

  /// Main text.
  final Color ink;

  /// Secondary text (AA on surface and surfaceAlt).
  final Color muted;
  final Color background;
  final Color surface;

  /// Inputs and tiles.
  final Color surfaceAlt;
  final Color border;
  final Color success;
  final Color successTint;
  final Color onSuccessTint;
  final Color warning;
  final Color warningTint;
  final Color onWarningTint;
  final Color danger;
  final Color dangerTint;
  final Color onDangerTint;
  final Color heroStart;
  final Color heroEnd;
  final Color onHero;
  final Color navBackground;
  final Color navForeground;
  final Color navForegroundMuted;
  final Color darkButton;
  final Color onDarkButton;
  final Color scrim;

  /// Product category thumbnails: violet, pink, mint, sky, peach.
  final List<CategoryTint> categoryTints;

  /// Runs from the leading top corner to the trailing bottom corner.
  LinearGradient heroGradient(TextDirection direction) => LinearGradient(
    begin: AlignmentDirectional.topStart.resolve(direction),
    end: AlignmentDirectional.bottomEnd.resolve(direction),
    colors: [heroStart, heroEnd],
  );

  static const light = AppColors(
    primary: KColors.primary,
    primaryStrong: KColors.primaryStrong,
    primaryFill: KColors.primaryStrong,
    onPrimary: KColors.white,
    primaryTint: KColors.primaryTint,
    ink: KColors.ink,
    muted: KColors.muted,
    background: KColors.surface,
    surface: KColors.surface,
    surfaceAlt: KColors.surfaceAlt,
    border: KColors.border,
    success: KColors.success,
    successTint: KColors.successTint,
    onSuccessTint: KColors.onSuccessTint,
    warning: KColors.warning,
    warningTint: KColors.warningTint,
    onWarningTint: KColors.onWarningTint,
    danger: KColors.danger,
    dangerTint: KColors.dangerTint,
    onDangerTint: KColors.onDangerTint,
    heroStart: KColors.primaryStrong,
    heroEnd: KColors.heroEnd,
    onHero: KColors.white,
    navBackground: KColors.ink,
    navForeground: KColors.white,
    navForegroundMuted: KColors.darkMuted,
    darkButton: KColors.ink,
    onDarkButton: KColors.white,
    scrim: KColors.scrim,
    categoryTints: [
      CategoryTint(foreground: KColors.violet, background: KColors.violetTint),
      CategoryTint(foreground: KColors.pink, background: KColors.dangerTint),
      CategoryTint(foreground: KColors.mint, background: KColors.successTint),
      CategoryTint(foreground: KColors.sky, background: KColors.skyTint),
      CategoryTint(foreground: KColors.peach, background: KColors.warningTint),
    ],
  );

  static const dark = AppColors(
    primary: KColors.primary,
    primaryStrong: KColors.darkPrimaryStrong,
    primaryFill: KColors.primaryStrong,
    onPrimary: KColors.white,
    primaryTint: KColors.darkPrimaryTint,
    ink: KColors.darkInk,
    muted: KColors.darkMuted,
    background: KColors.darkBackground,
    surface: KColors.darkSurface,
    surfaceAlt: KColors.darkSurfaceAlt,
    border: KColors.darkBorder,
    success: KColors.darkSuccess,
    successTint: KColors.darkSuccessTint,
    onSuccessTint: KColors.darkSuccess,
    warning: KColors.darkWarning,
    warningTint: KColors.darkWarningTint,
    onWarningTint: KColors.darkWarning,
    danger: KColors.darkDanger,
    dangerTint: KColors.darkDangerTint,
    onDangerTint: KColors.darkDanger,
    heroStart: KColors.primaryStrong,
    heroEnd: KColors.heroEnd,
    onHero: KColors.white,
    navBackground: KColors.darkNav,
    navForeground: KColors.white,
    navForegroundMuted: KColors.darkMuted,
    darkButton: KColors.darkInk,
    onDarkButton: KColors.ink,
    scrim: KColors.darkScrim,
    categoryTints: [
      CategoryTint(
        foreground: KColors.darkViolet,
        background: KColors.darkVioletTint,
      ),
      CategoryTint(
        foreground: KColors.darkPink,
        background: KColors.darkPinkTint,
      ),
      CategoryTint(
        foreground: KColors.darkSuccess,
        background: KColors.darkSuccessTint,
      ),
      CategoryTint(
        foreground: KColors.darkPrimaryStrong,
        background: KColors.darkPrimaryTint,
      ),
      CategoryTint(
        foreground: KColors.darkWarning,
        background: KColors.darkWarningTint,
      ),
    ],
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      primary: c(primary, other.primary),
      primaryStrong: c(primaryStrong, other.primaryStrong),
      primaryFill: c(primaryFill, other.primaryFill),
      onPrimary: c(onPrimary, other.onPrimary),
      primaryTint: c(primaryTint, other.primaryTint),
      ink: c(ink, other.ink),
      muted: c(muted, other.muted),
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceAlt: c(surfaceAlt, other.surfaceAlt),
      border: c(border, other.border),
      success: c(success, other.success),
      successTint: c(successTint, other.successTint),
      onSuccessTint: c(onSuccessTint, other.onSuccessTint),
      warning: c(warning, other.warning),
      warningTint: c(warningTint, other.warningTint),
      onWarningTint: c(onWarningTint, other.onWarningTint),
      danger: c(danger, other.danger),
      dangerTint: c(dangerTint, other.dangerTint),
      onDangerTint: c(onDangerTint, other.onDangerTint),
      heroStart: c(heroStart, other.heroStart),
      heroEnd: c(heroEnd, other.heroEnd),
      onHero: c(onHero, other.onHero),
      navBackground: c(navBackground, other.navBackground),
      navForeground: c(navForeground, other.navForeground),
      navForegroundMuted: c(navForegroundMuted, other.navForegroundMuted),
      darkButton: c(darkButton, other.darkButton),
      onDarkButton: c(onDarkButton, other.onDarkButton),
      scrim: c(scrim, other.scrim),
      categoryTints: [
        for (var i = 0; i < categoryTints.length; i++)
          categoryTints[i].lerp(other.categoryTints[i], t),
      ],
    );
  }
}
