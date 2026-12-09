import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'page_meta_model.freezed.dart';
part 'page_meta_model.g.dart';

/// Laravel's pagination `meta` (only the fields the app reads). Shared by
/// every paged list (customers, products).
@freezed
abstract class PageMetaModel with _$PageMetaModel {
  const factory({
    @JsonKey(name: 'current_page') required int currentPage,
    @JsonKey(name: 'last_page') required int lastPage,

    /// Every matching row across pages. Optional: older endpoints omit it.
    int? total,
  }) = _PageMetaModel;

  const new _();

  factory fromJson(Map<String, Object?> json) => _$PageMetaModelFromJson(json);

  /// Throws [InvalidDataException] for a page below 1.
  void check() {
    if (currentPage < 1) {
      throw const InvalidDataException('current_page must be >= 1');
    }
    if (total case final t? when t < 0) {
      throw const InvalidDataException('total must be >= 0');
    }
  }

  bool get hasMore => currentPage < lastPage;
}
