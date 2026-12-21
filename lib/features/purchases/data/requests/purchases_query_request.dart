import 'package:meta/meta.dart';

/// The query of `GET /purchases` (admin): [search] matches the purchase
/// number, the supplier and the supplier's invoice number. Newest first.
@immutable
final class PurchasesQueryRequest {
  const new({this.search = '', this.page = 1, this.perPage = 15});

  final String search;
  final int page;
  final int perPage;

  /// Blank values are left out.
  Map<String, Object?> toJson() => {
    if (search.trim().isNotEmpty) 'search': search.trim(),
    'page': page,
    'per_page': perPage,
  };

  @override
  bool operator ==(Object other) =>
      other is PurchasesQueryRequest &&
      other.search == search &&
      other.page == page &&
      other.perPage == perPage;

  @override
  int get hashCode => Object.hash(search, page, perPage);
}
