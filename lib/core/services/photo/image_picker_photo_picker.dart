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
  Future<PhotoPickResult> pick(PhotoSource source, {int limit = 1}) async {
    try {
      final files = switch (source) {
        PhotoSource.camera => [
          ?await _picker.pickImage(
            source: ImageSource.camera,
            maxWidth: _maxSide,
            maxHeight: _maxSide,
            imageQuality: _quality,
          ),
        ],
        // With a limit of 1 the plugin opens its single-photo picker.
        PhotoSource.gallery => await _picker.pickMultiImage(
          maxWidth: _maxSide,
          maxHeight: _maxSide,
          imageQuality: _quality,
          limit: limit,
        ),
      };
      if (files.isEmpty) return const PhotoPickCancelled();
      return PhotoPicked([
        for (final file in files)
          PickedPhoto(bytes: await file.readAsBytes(), fileName: file.name),
      ]);
    } on PlatformException catch (e) {
      return e.code.contains('access_denied')
          ? const PhotoPickDenied()
          : const PhotoPickFailed();
    } on Exception {
      return const PhotoPickFailed();
    }
  }
}
