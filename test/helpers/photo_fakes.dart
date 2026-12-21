import 'dart:convert';

import 'package:dental_warehouse/core/services/photo/photo_picker.dart';

/// A 96x96 PNG: a blue camera shape on light blue.
final samplePhoto = PickedPhoto(
  bytes: base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAGAAAABgCAIAAABt+uBvAAABmElEQVR4nO3azU0DQRAFYRs5A7IiIyIgIydDBkikgDjMhYOhxtstvxaquiKtZj71en/Y8/vH18l+7ym9gOkJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBF16D/fy+tl7wGNd3567DnXu+vxlCM3PWph6TrGBOqemVTUAzdRZ1ddWBZqssyqu0KsYVAKaPz6ryjqdIEggSCCo+U76cDdv6ib8xuWB/rjfXX/KMoVPsZ2ngcYHqwMlgfZ3HjSKAd2755RRBujYbiNGXuahAFBlEB4/RE4QJBAkECQQJBAkEBQAqjx8Pv7B1QmCMkDHBiHy3iM2QffuNvVWKHmK7e85+M4s/Bu0s/PsG8X8K9e1f99JQxMsbuZlHhIIEggqAWX/IbNfZZ1OEFQFmj9ExRU2TNBko/raek6xmUYtq2r7DHg15H5v4nfS/zWvYpBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkECQQJBAkEDQN0g6WIOTQUgmAAAAAElFTkSuQmCC',
  ),
  fileName: 'IMG_0001.jpg',
);

/// [PhotoPicker] for tests: answers [next] and records each source asked.
final class FakePhotoPicker implements PhotoPicker {
  PhotoPickResult next = PhotoPicked(samplePhoto);
  final List<PhotoSource> asked = [];

  @override
  Future<PhotoPickResult> pick(PhotoSource source) async {
    asked.add(source);
    return next;
  }
}
