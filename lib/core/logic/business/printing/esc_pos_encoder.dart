import 'dart:math';
import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/printing/mono_bitmap.dart';

/// Turns receipt images into ESC/POS bytes. The only place that knows the
/// printer's commands: every thermal printer shares it and only sends what
/// it returns (ADR-0009).
final class EscPosEncoder {
  const new();

  /// Rows sent at once: about 18 KB on 80 mm paper, well inside the
  /// printer's buffer.
  static const maxBandRows = 256;

  /// Lines fed before the cut, so the last text clears the blade.
  static const _feedLines = 3;

  /// `ESC @`: forget what an earlier, broken-off print left behind.
  static const _initialize = [0x1B, 0x40];

  /// `ESC d n`, then `GS V 65 0`: feed, then a full cut. A printer that
  /// only cuts partially does its own cut.
  static const List<int> _feedAndCut = [
    0x1B,
    0x64,
    _feedLines,
    0x1D,
    0x56,
    65,
    0,
  ];

  /// `ESC p 0 25 250`: a 50 ms pulse on pin 2, where cash drawers are wired.
  static const _openDrawer = [0x1B, 0x70, 0, 25, 250];

  /// One receipt made of [images], printed one under the other. Each chunk
  /// is complete commands, so a printer can pause between two of them.
  Iterable<Uint8List> encode(
    Iterable<MonoBitmap> images, {
    bool openDrawer = false,
  }) sync* {
    yield Uint8List.fromList(_initialize);
    for (final image in images) {
      for (var row = 0; row < image.height; row += maxBandRows) {
        yield _band(image, row, min(maxBandRows, image.height - row));
      }
    }
    yield Uint8List.fromList(_feedAndCut);
    if (openDrawer) yield Uint8List.fromList(_openDrawer);
  }

  /// `GS v 0 m xL xH yL yH data`: [count] rows from [first], at normal size.
  Uint8List _band(MonoBitmap image, int first, int count) {
    final perRow = image.bytesPerRow;
    return Uint8List.fromList([
      0x1D, 0x76, 0x30, 0, //
      perRow & 0xFF, perRow >> 8, //
      count & 0xFF, count >> 8, //
      ...image.rows(first, count),
    ]);
  }
}
