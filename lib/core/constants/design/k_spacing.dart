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

  /// Width a receipt is laid out at: an 80 mm thermal roll (72 mm
  /// printable, 576 dots). `ReceiptRenderer` prints it at 576 / 320 = 1.8
  /// dots per point.
  static const double receiptWidth = 320;

  /// The same for a 58 mm roll (384 dots, 1.5 per point): text is a little
  /// smaller there, so the table still has room for product names.
  static const double receiptWidthNarrow = 256;

  /// The QR code on a receipt: about 23 mm on paper.
  static const double receiptQr = 104;

  /// Height of the Sahli mark on login and splash.
  static const double appMark = 64;

  /// Height of the mark above the shop name on a receipt: about 9 mm.
  /// With the 8 points under it, a whole number of dots on both rolls, so
  /// the lines below stay sharp.
  static const double receiptMark = 42;

  /// Widest the scanner's aiming window grows (tablets); on phones it is
  /// a share of the screen width.
  static const double scanWindowMaxWidth = 360;
}
