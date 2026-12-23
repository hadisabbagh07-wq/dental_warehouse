/// Spacing scale (logical pixels). CLAUDE.md section 6: 4/8/12/16/20/24/32.
abstract final class KSpacing {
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
  static const double cartBar = 60;

  /// On-screen width of the receipt preview: an 80 mm thermal roll
  /// (72 mm printable, 576 dots). Phase 6 renders this widget to a bitmap
  /// at 576 / 320 = 1.8 pixels per point.
  static const double receiptWidth = 320;

  /// Size of the app mark on login and splash.
  static const double appMark = 64;

  /// Widest the scanner's aiming window grows (tablets); on phones it is
  /// a share of the screen width.
  static const double scanWindowMaxWidth = 360;
}
