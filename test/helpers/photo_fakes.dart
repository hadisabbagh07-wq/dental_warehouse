import 'dart:convert';

import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';

/// A 96x96 PNG: a blue camera shape on light blue.
final samplePhoto = PickedPhoto(
  bytes: base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAGAAAABgCAIAAABt+uBvAAABmElEQVR4nO3azU0DQRAFYRs5A7IiIyIgIydDBkikgDjMhYOhxtstvxaquiKtZj71en/Y8/vH18l+7ym9gOkJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBF16D/fy+tl7wGNd3567DnXu+vxlCM3PWph6TrGBOqemVTUAzdRZ1ddWBZqssyqu0KsYVAKaPz6ryjqdIEggSCCo+U76cDdv6ib8xuWB/rjfXX/KMoVPsZ2ngcYHqwMlgfZ3HjSKAd2755RRBujYbiNGXuahAFBlEB4/RE4QJBAkECQQJBAkEBQAqjx8Pv7B1QmCMkDHBiHy3iM2QffuNvVWKHmK7e85+M4s/Bu0s/PsG8X8K9e1f99JQxMsbuZlHhIIEggqAWX/IbNfZZ1OEFQFmj9ExRU2TNBko/raek6xmUYtq2r7DHg15H5v4nfS/zWvYpBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkEDQN0g6WIOTQUgmAAAAAElFTkSuQmCC',
  ),
  fileName: 'IMG_0001.jpg',
);

/// Six 64x64 PNGs that tell themselves apart: photo n is one colour with n
/// white squares.
final List<PickedPhoto> numberedPhotos = [
  for (final (i, data) in _numbered.indexed)
    PickedPhoto(bytes: base64Decode(data), fileName: 'IMG_${i + 1}.png'),
];

const _numbered = [
  'iVBORw0KGgoAAAANSUhEUgAAAEAAAABAAQMAAACQp+OdAAAABlBMVEX///8lY+sSTFThAAAAHElEQVR4nGP8zwABTAyDhMEoQC+7GAed34ceAwAsNAKOtJ+DvwAAAABJRU5ErkJggg==',
  'iVBORw0KGgoAAAANSUhEUgAAAEAAAABAAQMAAACQp+OdAAAABlBMVEX///8Wo0peSksYAAAAHklEQVR4nGP8zwABTAyDhMEocJCFPnYxDjq/Dz0GAHWbA1Nd5ZbQAAAAAElFTkSuQmCC',
  'iVBORw0KGgoAAAANSUhEUgAAAEAAAABAAQMAAACQp+OdAAAABlBMVEX////ZdwZeh5fFAAAAI0lEQVR4nGP8zwABTAyDgsHwn4H/APMHhv90sItxkPl9KDIATt0GOzHPJB8AAAAASUVORK5CYII=',
  'iVBORw0KGgoAAAANSUhEUgAAAEAAAABAAQMAAACQp+OdAAAABlBMVEX////cJibAghnzAAAAKklEQVR4nGP8zwABTAyDgsHwn4H/APMHhv90sIuRan5nFKCxU2ngZuowAO1IB0rLn1gxAAAAAElFTkSuQmCC',
  'iVBORw0KGgoAAAANSUhEUgAAAEAAAABAAQMAAACQp+OdAAAABlBMVEX///98Ou3zOwL2AAAALUlEQVR4nGP8zwABTAyDgsHwn4H/APMHhv90sIuRan5nFDjIQlOn0sDN1GEAAKwrCA8gibClAAAAAElFTkSuQmCC',
  'iVBORw0KGgoAAAANSUhEUgAAAEAAAABAAQMAAACQp+OdAAAABlBMVEX///8IkbIW5Os9AAAAJklEQVR4nGP8zwABTAyDgsHwn4H/APMHhv90sIuRSn4fim6mFgMAei8K97nWpu4AAAAASUVORK5CYII=',
];

/// [product] with [photos], as the target server sends them.
ProductModel withPhotos(ProductModel product, List<PickedPhoto> photos) {
  final urls = [
    for (final p in photos)
      UriData.fromBytes(p.bytes, mimeType: 'image/png').toString(),
  ];
  return ProductModel.fromJson({
    ...product.toJson(),
    'category': product.category.toJson(),
    'prices': product.prices.toJson(),
    'image_url': urls.firstOrNull,
    'images': [
      for (final (i, url) in urls.indexed)
        {'id': i + 1, 'url': url, 'sort_order': i, 'is_primary': i == 0},
    ],
  });
}

/// [PhotoPicker] for tests: answers [next] and records each source asked.
final class FakePhotoPicker implements PhotoPicker {
  PhotoPickResult next = PhotoPicked([samplePhoto]);
  final List<PhotoSource> asked = [];

  /// The limit of the last [pick].
  int? limit;

  @override
  Future<PhotoPickResult> pick(PhotoSource source, {int limit = 1}) async {
    this.limit = limit;
    asked.add(source);
    return next;
  }
}
