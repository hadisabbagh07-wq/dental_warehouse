import 'dart:io';
import 'dart:typed_data';

import 'package:dental_warehouse/features/scan/repo/photo_files.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

img.Image _decode(List<int> bytes) =>
    img.decodeJpg(bytes is Uint8List ? bytes : Uint8List.fromList(bytes))!;

void main() {
  group('shrinkToJpeg', () {
    test('a wide photo gets a 1024 px width, keeping its shape', () {
      final photo = img.encodePng(img.Image(width: 2000, height: 1000));
      final out = _decode(shrinkToJpeg(photo)!);
      expect((out.width, out.height), (1024, 512));
    });

    test('a tall photo gets a 1024 px height', () {
      final photo = img.encodeJpg(img.Image(width: 1500, height: 3000));
      final out = _decode(shrinkToJpeg(photo)!);
      expect((out.width, out.height), (512, 1024));
    });

    test('a small photo is never enlarged, only re-encoded as JPEG', () {
      final photo = img.encodePng(img.Image(width: 640, height: 480));
      final jpeg = shrinkToJpeg(photo)!;
      // JPEG files start with FF D8.
      expect(jpeg.take(2), [0xFF, 0xD8]);
      final out = _decode(jpeg);
      expect((out.width, out.height), (640, 480));
    });

    test('a photo taken sideways is turned upright first', () {
      final sideways = img.Image(width: 2000, height: 1000)
        ..exif.imageIfd.orientation = 6;
      final out = _decode(shrinkToJpeg(img.encodeJpg(sideways))!);
      expect((out.width, out.height), (512, 1024));
    });

    test('bytes that are not an image give null', () {
      expect(shrinkToJpeg(Uint8List.fromList([1, 2, 3, 4])), isNull);
    });
  });

  group('DevicePhotoFiles', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('photo_files'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('shrink writes a small JPEG beside the photo', () async {
      final photo = File('${dir.path}/p.jpg')
        ..writeAsBytesSync(img.encodeJpg(img.Image(width: 3000, height: 2000)));
      final small = await const DevicePhotoFiles().shrink(photo.path);
      expect(small, '${photo.path}_1024.jpg');
      final out = _decode(File(small).readAsBytesSync());
      expect(out.width, 1024);
    });

    test('shrink of a file that is not an image throws', () async {
      final photo = File('${dir.path}/p.jpg')..writeAsStringSync('no');
      await expectLater(
        const DevicePhotoFiles().shrink(photo.path),
        throwsFormatException,
      );
    });

    test('delete removes the photo and never throws', () async {
      final photo = File('${dir.path}/p.jpg')..writeAsStringSync('x');
      await const DevicePhotoFiles().delete(photo.path);
      expect(photo.existsSync(), isFalse);
      await const DevicePhotoFiles().delete(photo.path);
      await const DevicePhotoFiles().delete('${dir.path}/missing/x.jpg');
    });
  });
}
