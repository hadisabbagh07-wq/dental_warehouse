/// Spacing scale (logical pixels). CLAUDE.md section 6: 4/8/12/16/20/24/32.
abstract final class AppSpacing {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;

  /// Minimum touch target (Material and CLAUDE.md: 48dp).
  static const double minTouchTarget = 48;

  /// Widest a single-column form grows on tablets (login, edit screens).
  static const double formMaxWidth = 420;

  /// Space kept free under scrolling content for the floating pill nav.
  static const double bottomNavClearance = 96;

  /// Size of the app mark on login and splash.
  static const double appMark = 64;
}
