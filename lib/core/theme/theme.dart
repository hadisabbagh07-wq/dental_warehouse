import 'package:dental_warehouse/core/constants/design/k_fonts.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/app_colors.dart';
import 'package:dental_warehouse/core/theme/app_elevation.dart';
import 'package:dental_warehouse/core/theme/app_typography.dart';
import 'package:material_ui/material_ui.dart';

/// Builds Material 3 themes from the semantic tokens.
abstract final class AppTheme {
  static ThemeData light() =>
      _build(Brightness.light, AppColors.light, AppElevation.light);

  static ThemeData dark() =>
      _build(Brightness.dark, AppColors.dark, AppElevation.dark);

  static ThemeData _build(
    Brightness brightness,
    AppColors colors,
    AppElevation elevation,
  ) {
    final typography = AppTypography.withColors(
      ink: colors.ink,
      muted: colors.muted,
    );
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.primaryFill,
      onPrimary: colors.onPrimary,
      primaryContainer: colors.primaryTint,
      onPrimaryContainer: colors.primaryStrong,
      secondary: colors.primary,
      onSecondary: colors.onPrimary,
      error: colors.danger,
      onError: colors.onPrimary,
      errorContainer: colors.dangerTint,
      onErrorContainer: colors.onDangerTint,
      surface: colors.surface,
      onSurface: colors.ink,
      onSurfaceVariant: colors.muted,
      surfaceContainerHighest: colors.surfaceAlt,
      outline: colors.border,
      outlineVariant: colors.border,
      scrim: colors.scrim,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: KFonts.family,
      scaffoldBackgroundColor: colors.background,
      textTheme: TextTheme(
        displaySmall: typography.display,
        headlineSmall: typography.headline,
        titleMedium: typography.title,
        bodyLarge: typography.body,
        bodyMedium: typography.body,
        labelLarge: typography.label,
        bodySmall: typography.caption,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.ink,
        surfaceTintColor: colors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: typography.title,
      ),
      dividerTheme: DividerThemeData(color: colors.border, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceAlt,
        hintStyle: typography.body.copyWith(color: colors.muted),
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: KSpacing.s16,
          vertical: KSpacing.s12,
        ),
        border: const OutlineInputBorder(
          borderRadius: KRadii.cardAll,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: KRadii.cardAll,
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      extensions: [colors, typography, elevation],
    );
  }
}
