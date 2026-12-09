import 'package:material_ui/material_ui.dart';

/// Window size classes (Material 3 breakpoints: 600 and 840 dp).
enum ScreenSize {
  compact,
  medium,
  expanded;

  static ScreenSize forWidth(double width) => switch (width) {
    < 600 => compact,
    < 840 => medium,
    _ => expanded,
  };
}

/// Layout proportions only (CLAUDE.md section 6): widths, grid columns and
/// max widths. Font sizes come from the theme type scale, so the system
/// text-size setting keeps working; spacing and radii come from `KSpacing` /
/// `KRadii`. Replaces `responsive_sizer` (unmaintained since March 2024).
extension Responsive on BuildContext {
  /// Logical width of the window, rebuilding only when the size changes.
  double get screenWidth => MediaQuery.sizeOf(this).width;

  ScreenSize get screenSize => ScreenSize.forWidth(screenWidth);

  /// [percent] of the window width (0 to 100).
  double widthPercent(double percent) {
    assert(percent >= 0 && percent <= 100, 'percent must be 0..100');
    return screenWidth * percent / 100;
  }

  /// Columns for a grid, by size class.
  int gridColumns({int compact = 2, int medium = 3, int expanded = 4}) =>
      switch (screenSize) {
        ScreenSize.compact => compact,
        ScreenSize.medium => medium,
        ScreenSize.expanded => expanded,
      };

  /// [maxWidth] or the window width, whichever is smaller (forms, sheets).
  double constrainedWidth(double maxWidth) =>
      screenWidth < maxWidth ? screenWidth : maxWidth;
}
