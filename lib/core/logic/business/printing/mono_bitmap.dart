import 'dart:typed_data';

import 'package:meta/meta.dart';

/// A black and white picture as a thermal printer takes it: one bit per
/// dot, 1 prints, the first dot of a row in the highest bit, every row
/// padded to whole bytes.
@immutable
final class MonoBitmap {
  new({required this.width, required this.height, required this.bytes}) {
    if (width <= 0 || height <= 0 || bytes.length != bytesPerRow * height) {
      throw ArgumentError('${bytes.length} bytes for $width x $height dots');
    }
  }

  /// Packs an RGBA picture (4 bytes per pixel), as Flutter renders the
  /// receipt. A pixel darker than [threshold] prints; a transparent one is
  /// paper. Text only: a photo or a logo would need dithering.
  factory fromRgba(
    Uint8List rgba, {
    required int width,
    required int height,
    int threshold = textThreshold,
  }) {
    if (width <= 0 || height <= 0 || rgba.length != width * height * 4) {
      throw ArgumentError('${rgba.length} bytes for $width x $height pixels');
    }
    final perRow = (width + 7) ~/ 8;
    final bytes = Uint8List(perRow * height);
    var pixel = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++, pixel += 4) {
        // Brightness out of 255, in whole numbers (BT.601 weights).
        final light =
            (rgba[pixel] * 299 +
                rgba[pixel + 1] * 587 +
                rgba[pixel + 2] * 114) ~/
            1000;
        final alpha = rgba[pixel + 3];
        final onPaper = (light * alpha + 255 * (255 - alpha)) ~/ 255;
        if (onPaper < threshold) {
          bytes[y * perRow + (x >> 3)] |= 0x80 >> (x & 7);
        }
      }
    }
    return MonoBitmap(width: width, height: height, bytes: bytes);
  }

  /// Above the middle (128), so the soft edges of thin Arabic strokes
  /// print instead of breaking up.
  static const textThreshold = 160;

  final int width;
  final int height;
  final Uint8List bytes;

  int get bytesPerRow => (width + 7) ~/ 8;

  /// The packed bytes of [count] rows from row [first].
  Uint8List rows(int first, int count) => Uint8List.sublistView(
    bytes,
    first * bytesPerRow,
    (first + count) * bytesPerRow,
  );
}
