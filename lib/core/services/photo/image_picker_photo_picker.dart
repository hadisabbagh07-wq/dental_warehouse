import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

/// [PhotoPicker] over the `image_picker` plugin (flutter.dev). Photos are
/// scaled to at most 1600 px and saved as JPEG quality 85, which keeps an
/// upload small on a phone network. The plugin asks for camera or library
/// access in context; a refusal is [PhotoPickDenied].
final class ImagePickerPhotoPicker implements PhotoPicker {
  new([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  static const _maxSide = 1600.0;
  static const _quality = 85;

  @override
  Future<PhotoPickResult> pick(PhotoSource source) async {
    try {
      final file = await _picker.pickImage(
        source: switch (source) {
          PhotoSource.camera => ImageSource.camera,
          PhotoSource.gallery => ImageSource.gallery,
        },
        maxWidth: _maxSide,
        maxHeight: _maxSide,
        imageQuality: _quality,
      );
      if (file == null) return const PhotoPickCancelled();
      return PhotoPicked(
        PickedPhoto(bytes: await file.readAsBytes(), fileName: file.name),
      );
    } on PlatformException catch (e) {
      return e.code.contains('access_denied')
          ? const PhotoPickDenied()
          : const PhotoPickFailed();
    } on Exception {
      return const PhotoPickFailed();
    }
  }
}
