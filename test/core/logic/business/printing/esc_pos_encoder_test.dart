import 'dart:typed_data';

import 'package:dental_warehouse/core/logic/business/printing/esc_pos_encoder.dart';
import 'package:dental_warehouse/core/logic/business/printing/mono_bitmap.dart';
import 'package:dental_warehouse/core/logic/business/printing/paper_width.dart';
import 'package:flutter_test/flutter_test.dart';

MonoBitmap _bitmap(int width, int height) {
  final perRow = (width + 7) ~/ 8;
  return MonoBitmap(
    width: width,
    height: height,
    // Each row carries its own number, so a lost or moved row shows.
    bytes: Uint8List.fromList([
      for (var y = 0; y < height; y++) ...List.filled(perRow, y % 256),
    ]),
  );
}

const _start = [0x1B, 0x40];
const _feedAndCut = [0x1B, 0x64, 3, 0x1D, 0x56, 65, 0];
const _drawer = [0x1B, 0x70, 0, 25, 250];

void main() {
  const encoder = EscPosEncoder();

  test('80 mm prints 576 dots and 58 mm prints 384', () {
    expect(PaperWidth.mm80.dots, 576);
    expect(PaperWidth.mm58.dots, 384);
  });

  test('a receipt starts clean, prints, then feeds and cuts fully', () {
    final chunks = encoder.encode([_bitmap(8, 1)]).toList();
    expect(chunks.first, _start);
    expect(chunks[1], [0x1D, 0x76, 0x30, 0, 1, 0, 1, 0, 0]);
    expect(chunks.last, _feedAndCut);
    expect(chunks, hasLength(3));
  });

  test('the raster header carries the width in bytes and the rows', () {
    List<int> header(PaperWidth paper, int rows) =>
        encoder.encode([_bitmap(paper.dots, rows)]).elementAt(1).sublist(0, 8);
    expect(header(PaperWidth.mm80, 200), [
      0x1D, 0x76, 0x30, 0, 72, 0, 200, 0, //
    ]);
    expect(header(PaperWidth.mm58, 200), [
      0x1D, 0x76, 0x30, 0, 48, 0, 200, 0, //
    ]);
    // 256 rows: the low byte is 0 and the high byte is 1.
    expect(header(PaperWidth.mm80, 256), [
      0x1D, 0x76, 0x30, 0, 72, 0, 0, 1, //
    ]);
  });

  test('a long receipt is sent in bands, the last one short', () {
    final receipt = _bitmap(PaperWidth.mm80.dots, 600);
    final bands = encoder.encode([receipt]).toList().sublist(1, 4);
    expect([for (final b in bands) b[6] + b[7] * 256], [256, 256, 88]);
    expect(
      [for (final b in bands) ...b.sublist(8)],
      receipt.bytes,
      reason: 'every row once, in order',
    );
  });

  test('an exact number of bands adds no empty one', () {
    expect(encoder.encode([_bitmap(8, 512)]), hasLength(1 + 2 + 1));
  });

  test('several images print one after the other, with one cut', () {
    final chunks = encoder.encode([_bitmap(8, 300), _bitmap(8, 10)]).toList();
    expect(
      [for (final c in chunks.sublist(1, 4)) c[6] + c[7] * 256],
      [256, 44, 10],
    );
    expect(chunks, hasLength(5));
  });

  test('the drawer opens only when asked, after the cut', () {
    final chunks = encoder.encode([_bitmap(8, 1)], openDrawer: true).toList();
    expect(chunks.last, _drawer);
    expect(chunks[chunks.length - 2], _feedAndCut);
    expect(
      encoder.encode([_bitmap(8, 1)]).any((c) => c[0] == 0x1B && c[1] == 0x70),
      isFalse,
    );
  });
}
