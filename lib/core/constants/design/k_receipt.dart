import 'package:dental_warehouse/core/constants/design/k_fonts.dart';
import 'package:flutter/painting.dart';

/// The text and the spacing of printed receipts, apart from the app theme
/// so that one can change without the other. Text is about 15% smaller
/// than on screen and lines are tighter, to use less paper.
///
/// An 80 mm roll prints 1.8 dots per point and a 58 mm roll 1.5, at 8 dots
/// per mm. [small], the smallest text, has room for letters 2.7 mm tall on
/// the wide roll: do not go below it without a print on real paper.
///
/// The styles have no colour: `ReceiptPaperWidget` gives them its ink.
abstract final class KReceipt {
  /// The shop name.
  static const name = TextStyle(
    fontFamily: KFonts.family,
    fontSize: 23,
    height: 30 / 23,
    fontWeight: FontWeight.w700,
  );

  /// The invoice number and the strong amounts.
  static const number = TextStyle(
    fontFamily: KFonts.family,
    fontSize: 18,
    height: 25 / 18,
    fontWeight: FontWeight.w700,
  );

  /// What the paper is, and the label of a strong amount.
  static const title = TextStyle(
    fontFamily: KFonts.family,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
  );

  static const body = TextStyle(
    fontFamily: KFonts.family,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
  );

  static const strong = TextStyle(
    fontFamily: KFonts.family,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w600,
  );

  /// The address, the table and the amount in words.
  static const small = TextStyle(
    fontFamily: KFonts.family,
    fontSize: 12,
    height: 17 / 12,
    fontWeight: FontWeight.w500,
  );

  /// Above and below a dashed line, and around the paper.
  static const double gap = 4;

  /// Inside the table and the totals box, above and below the text.
  static const double cell = 2;

  /// Beside the paper's text, and between two texts on one line.
  static const double side = 8;

  /// Height of the Sahli mark: about 6 mm. With the [gap] under it, a
  /// whole number of dots on both rolls, so the lines below stay sharp.
  static const double mark = 26;
}
