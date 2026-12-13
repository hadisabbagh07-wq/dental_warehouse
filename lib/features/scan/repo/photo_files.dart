import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// The photo files of one recognition. An interface so tests need no
/// files.
abstract interface class PhotoFiles {
  /// A copy of the photo at [path] as a JPEG whose longest side is at
  /// most 1024 px (Phase 5 decision D5), for upload. Throws when the
  /// photo cannot be read.
  Future<String> shrink(String path);

  /// Deletes the photo at [path]. Photos are never kept: each is deleted
  /// once recognition is over. Never throws.
  Future<void> delete(String path);
}

/// [PhotoFiles] on the device's file system. Resizing runs in another
/// isolate so the screen stays smooth.
final class DevicePhotoFiles implements PhotoFiles {
  const new();

  @override
  Future<String> shrink(String path) async {
    final bytes = await File(path).readAsBytes();
    final jpeg = await Isolate.run(() => shrinkToJpeg(bytes));
    if (jpeg == null) throw FormatException('not an image', path);
    final out = File('${path}_1024.jpg');
    await out.writeAsBytes(jpeg, flush: true);
    return out.path;
  }

  @override
  Future<void> delete(String path) async {
    try {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // Already gone or not ours to delete: nothing to do.
    }
  }
}

/// The photo in [bytes] turned upright (EXIF orientation), scaled so its
/// longest side is at most [maxSide] (never enlarged), as a JPEG of
/// [quality]. Null when [bytes] is not an image.
Uint8List? shrinkToJpeg(
  Uint8List bytes, {
  int maxSide = 1024,
  int quality = 85,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final upright = img.bakeOrientation(decoded);
  final longest = math.max(upright.width, upright.height);
  final sized = longest <= maxSide
      ? upright
      : upright.width >= upright.height
      ? img.copyResize(upright, width: maxSide)
      : img.copyResize(upright, height: maxSide);
  return img.encodeJpg(sized, quality: quality);
}
