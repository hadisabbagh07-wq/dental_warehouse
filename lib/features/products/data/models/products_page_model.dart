import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:meta/meta.dart';

/// One page of active products. [cachedAt] is set when the page came from
/// the device cache (offline), so the screen can say how old it is.
@immutable
final class ProductsPageModel {
  const new({
    required this.items,
    required this.pagination,
    this.cachedAt,
    this.unreadable = 0,
  });

  final List<ProductModel> items;
  final Pagination pagination;
  final DateTime? cachedAt;

  /// Products of this page the app could not read and left out.
  final int unreadable;

  bool get hasMore => pagination.hasMore;
}
