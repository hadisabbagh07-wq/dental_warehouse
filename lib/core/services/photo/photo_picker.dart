import 'dart:typed_data';

import 'package:meta/meta.dart';

/// Where a photo comes from.
enum PhotoSource { camera, gallery }

/// A photo taken or chosen on the device, already scaled down for upload.
@immutable
final class PickedPhoto {
  const new({required this.bytes, required this.fileName});

  final Uint8List bytes;

  /// The file name sent with the upload (`IMG_0001.jpg`).
  final String fileName;
}

/// What happened when the user was asked for a photo.
@immutable
sealed class PhotoPickResult {
  const new();
}

/// At least one photo, in the order chosen. An old Android picker can
/// ignore the limit and answer more than asked.
final class PhotoPicked extends PhotoPickResult {
  const new(this.photos);

  final List<PickedPhoto> photos;
}

/// The user closed the camera or gallery without a photo.
final class PhotoPickCancelled extends PhotoPickResult {
  const new();
}

/// The camera or photo library is not allowed (settings).
final class PhotoPickDenied extends PhotoPickResult {
  const new();
}

/// Any other failure (no camera, unreadable file).
final class PhotoPickFailed extends PhotoPickResult {
  const new();
}

/// Error codes for a photo that could not be taken; the UI maps them to
/// Arabic copy.
abstract final class PhotoError {
  static const accessDenied = 'photo_access_denied';
  static const failed = 'photo_failed';

  /// More photos were chosen than there was room for.
  static const tooMany = 'photo_too_many';
}

/// Takes a photo, or chooses up to `limit` of them from the library.
/// Cubits depend on this interface, so tests
/// use a fake; the app uses `ImagePickerPhotoPicker`.
abstract interface class PhotoPicker {
  Future<PhotoPickResult> pick(PhotoSource source, {int limit = 1});
}
