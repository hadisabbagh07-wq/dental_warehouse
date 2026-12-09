import 'package:freezed_annotation/freezed_annotation.dart';

part 'brand_model.freezed.dart';

extension type const BrandId(int value);

@freezed
abstract class BrandModel with _$BrandModel {
  const factory({required BrandId id, required String name}) = _BrandModel;
}
