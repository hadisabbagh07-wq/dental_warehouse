import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'page_data.g.dart';

/// A paged list: `{items, pagination}` (docs/api_contract.md).
@immutable
@JsonSerializable(
  fieldRename: FieldRename.snake,
  genericArgumentFactories: true,
  createToJson: false,
)
final class PageData<T> {
  const new({required this.items, required this.pagination});

  factory fromJson(
    Map<String, Object?> json,
    T Function(Object? json) fromJsonT,
  ) => _$PageDataFromJson(json, fromJsonT);

  final List<T> items;
  final Pagination pagination;
}

/// Laravel's paginator, as the envelope sends it.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
final class Pagination {
  const new({
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  /// Throws [InvalidDataException] for impossible values.
  factory fromJson(Map<String, Object?> json) {
    final page = _$PaginationFromJson(json);
    if (page.currentPage < 1 ||
        page.lastPage < 1 ||
        page.perPage < 1 ||
        page.total < 0) {
      throw InvalidDataException('Bad pagination: $json');
    }
    return page;
  }

  final int currentPage;
  final int lastPage;
  final int perPage;

  /// Every matching row across pages.
  final int total;

  bool get hasMore => currentPage < lastPage;

  @override
  bool operator ==(Object other) =>
      other is Pagination &&
      other.currentPage == currentPage &&
      other.lastPage == lastPage &&
      other.perPage == perPage &&
      other.total == total;

  @override
  int get hashCode => Object.hash(currentPage, lastPage, perPage, total);

  @override
  String toString() => 'Pagination($currentPage/$lastPage, $perPage, $total)';
}
