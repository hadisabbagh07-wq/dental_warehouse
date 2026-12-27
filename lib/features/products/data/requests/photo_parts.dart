import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dio/dio.dart';

/// [photos] as the multipart files `images[]`, in order (the first is the
/// main photo of a new product).
List<MapEntry<String, MultipartFile>> photoParts(List<PickedPhoto> photos) => [
  for (final photo in photos)
    MapEntry(
      'images[]',
      MultipartFile.fromBytes(photo.bytes, filename: photo.fileName),
    ),
];
