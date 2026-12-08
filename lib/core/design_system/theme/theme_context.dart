import 'package:dental_warehouse/core/design_system/theme/app_colors.dart';
import 'package:dental_warehouse/core/design_system/theme/app_elevation.dart';
import 'package:dental_warehouse/core/design_system/theme/app_typography.dart';
import 'package:material_ui/material_ui.dart';

/// Short access to the design tokens: `context.colors.primary`,
/// `context.typo.price`. Features use these, never raw values.
extension ThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  AppTypography get typo => Theme.of(this).extension<AppTypography>()!;
  AppElevation get elevation => Theme.of(this).extension<AppElevation>()!;
}
