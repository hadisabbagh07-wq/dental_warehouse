import 'package:dental_warehouse/core/design_system/tokens/app_palette.dart';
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
    primary: AppPalette.primary,
    primaryStrong: AppPalette.primaryStrong,
    primaryFill: AppPalette.primaryStrong,
    onPrimary: AppPalette.white,
    primaryTint: AppPalette.primaryTint,
    ink: AppPalette.ink,
    muted: AppPalette.muted,
    background: AppPalette.surface,
    surface: AppPalette.surface,
    surfaceAlt: AppPalette.surfaceAlt,
    border: AppPalette.border,
    success: AppPalette.success,
    successTint: AppPalette.successTint,
    onSuccessTint: AppPalette.onSuccessTint,
    warning: AppPalette.warning,
    warningTint: AppPalette.warningTint,
    onWarningTint: AppPalette.onWarningTint,
    danger: AppPalette.danger,
    dangerTint: AppPalette.dangerTint,
    onDangerTint: AppPalette.onDangerTint,
    heroStart: AppPalette.primaryStrong,
    heroEnd: AppPalette.heroEnd,
    onHero: AppPalette.white,
    navBackground: AppPalette.ink,
    navForeground: AppPalette.white,
    navForegroundMuted: AppPalette.darkMuted,
    darkButton: AppPalette.ink,
    onDarkButton: AppPalette.white,
    scrim: AppPalette.scrim,
    categoryTints: [
      CategoryTint(
        foreground: AppPalette.violet,
        background: AppPalette.violetTint,
      ),
      CategoryTint(
        foreground: AppPalette.pink,
        background: AppPalette.dangerTint,
      ),
      CategoryTint(
        foreground: AppPalette.mint,
        background: AppPalette.successTint,
      ),
      CategoryTint(foreground: AppPalette.sky, background: AppPalette.skyTint),
      CategoryTint(
        foreground: AppPalette.peach,
        background: AppPalette.warningTint,
      ),
    ],
  );

  static const dark = AppColors(
    primary: AppPalette.primary,
    primaryStrong: AppPalette.darkPrimaryStrong,
    primaryFill: AppPalette.primaryStrong,
    onPrimary: AppPalette.white,
    primaryTint: AppPalette.darkPrimaryTint,
    ink: AppPalette.darkInk,
    muted: AppPalette.darkMuted,
    background: AppPalette.darkBackground,
    surface: AppPalette.darkSurface,
    surfaceAlt: AppPalette.darkSurfaceAlt,
    border: AppPalette.darkBorder,
    success: AppPalette.darkSuccess,
    successTint: AppPalette.darkSuccessTint,
    onSuccessTint: AppPalette.darkSuccess,
    warning: AppPalette.darkWarning,
    warningTint: AppPalette.darkWarningTint,
    onWarningTint: AppPalette.darkWarning,
    danger: AppPalette.darkDanger,
    dangerTint: AppPalette.darkDangerTint,
    onDangerTint: AppPalette.darkDanger,
    heroStart: AppPalette.primaryStrong,
    heroEnd: AppPalette.heroEnd,
    onHero: AppPalette.white,
    navBackground: AppPalette.darkNav,
    navForeground: AppPalette.white,
    navForegroundMuted: AppPalette.darkMuted,
    darkButton: AppPalette.darkInk,
    onDarkButton: AppPalette.ink,
    scrim: AppPalette.darkScrim,
    categoryTints: [
      CategoryTint(
        foreground: AppPalette.darkViolet,
        background: AppPalette.darkVioletTint,
      ),
      CategoryTint(
        foreground: AppPalette.darkPink,
        background: AppPalette.darkPinkTint,
      ),
      CategoryTint(
        foreground: AppPalette.darkSuccess,
        background: AppPalette.darkSuccessTint,
      ),
      CategoryTint(
        foreground: AppPalette.darkPrimaryStrong,
        background: AppPalette.darkPrimaryTint,
      ),
      CategoryTint(
        foreground: AppPalette.darkWarning,
        background: AppPalette.darkWarningTint,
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
