import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/printing/mono_bitmap.dart';
import 'package:flutter_test/flutter_test.dart';

/// RGBA bytes of a picture given one grey level per pixel.
Uint8List _grey(List<int> levels, {int alpha = 255}) => Uint8List.fromList([
  for (final g in levels) ...[g, g, g, alpha],
]);

void main() {
  group('MonoBitmap.fromRgba', () {
    test('the first pixel is the highest bit, and 1 prints', () {
      final bitmap = MonoBitmap.fromRgba(
        _grey([0, 255, 0, 255, 255, 255, 255, 0]),
        width: 8,
        height: 1,
      );
      expect(bitmap.bytes, [0xA1]);
    });

    test('a width that is not a multiple of 8 pads each row with white', () {
      final bitmap = MonoBitmap.fromRgba(
        _grey(List.filled(20, 0)),
        width: 10,
        height: 2,
      );
      expect(bitmap.bytesPerRow, 2);
      expect(bitmap.bytes, [0xFF, 0xC0, 0xFF, 0xC0]);
    });

    test('grey below the threshold prints, grey at it does not', () {
      final bitmap = MonoBitmap.fromRgba(
        _grey([99, 100, 101, 255, 255, 255, 255, 255]),
        width: 8,
        height: 1,
        threshold: 100,
      );
      expect(bitmap.bytes, [0x80]);
    });

    test('the default threshold keeps the soft edges of thin text', () {
      final bitmap = MonoBitmap.fromRgba(
        _grey([140, 200, 255, 255, 255, 255, 255, 255]),
        width: 8,
        height: 1,
      );
      expect(bitmap.bytes, [0x80]);
    });

    test('colours are read by brightness: blue prints, yellow does not', () {
      final bitmap = MonoBitmap.fromRgba(
        Uint8List.fromList([0, 0, 255, 255, 255, 255, 0, 255]),
        width: 2,
        height: 1,
      );
      expect(bitmap.bytes, [0x80]);
    });

    test('transparent pixels are paper', () {
      final bitmap = MonoBitmap.fromRgba(
        _grey(List.filled(8, 0), alpha: 0),
        width: 8,
        height: 1,
      );
      expect(bitmap.bytes, [0]);
    });

    test('a wrong byte count or an empty size is refused', () {
      expect(
        () => MonoBitmap.fromRgba(Uint8List(4), width: 2, height: 1),
        throwsArgumentError,
      );
      expect(
        () => MonoBitmap.fromRgba(Uint8List(0), width: 0, height: 0),
        throwsArgumentError,
      );
    });
  });

  test('rows returns the packed bytes of a slice', () {
    final bitmap = MonoBitmap(
      width: 8,
      height: 3,
      bytes: Uint8List.fromList([1, 2, 3]),
    );
    expect(bitmap.rows(1, 2), [2, 3]);
  });

  test('a bitmap whose bytes do not match its size is refused', () {
    expect(
      () => MonoBitmap(width: 9, height: 2, bytes: Uint8List(2)),
      throwsArgumentError,
    );
  });
}
