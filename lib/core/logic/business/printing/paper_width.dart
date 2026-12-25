/// The paper roll in the printer. Thermal heads print 8 dots per mm
/// (203 dpi), and a roll has a margin the head does not reach.
enum PaperWidth {
  /// 80 mm roll, 72 mm printable.
  mm80(576),

  /// 58 mm roll, 48 mm printable.
  mm58(384);

  new(this.dots);

  /// Printable width in dots: the width of the receipt image.
  final int dots;
}
