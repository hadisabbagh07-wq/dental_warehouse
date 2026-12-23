import 'package:meta/meta.dart';

/// One row of `GET /products`, not decoded yet. The repo decodes each row
/// on its own, so one product the app cannot read never hides the page.
@immutable
final class ProductRowModel {
  const new(this.json);

  const factory fromJson(Map<String, Object?> json) = ProductRowModel;

  final Map<String, Object?> json;
}
