import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:meta/meta.dart';

/// Why the scanner was opened.
enum ScanPurpose {
  /// From the sale: every known code adds one to the sale; the scanner
  /// stays open for the next item (Phase 5 decision D2).
  sale,

  /// From the catalog search: the first known code opens the product.
  catalog,

  /// From a barcode field: the first readable code goes into the field.
  /// Nothing is looked up.
  barcode,
}

/// What a screen passes to the `/scan` route as `extra`.
@immutable
final class ScanRequestModel {
  const new({required this.purpose, this.inCart = const {}});

  const new sale({this.inCart = const {}}) : purpose = ScanPurpose.sale;

  const new catalog() : purpose = ScanPurpose.catalog, inCart = const {};

  const new barcode() : purpose = ScanPurpose.barcode, inCart = const {};

  final ScanPurpose purpose;

  /// Quantities already on the sale, so the scanner stops at the stock.
  final Map<int, int> inCart;
}

/// One product scanned during a sale, and how many times.
@immutable
final class ScannedLineModel {
  const new({required this.product, required this.quantity});

  final ProductModel product;
  final int quantity;

  @override
  bool operator ==(Object other) =>
      other is ScannedLineModel &&
      other.product == product &&
      other.quantity == quantity;

  @override
  int get hashCode => Object.hash(product, quantity);
}

/// What `/scan` returns when it closes. Closing without a result returns
/// null.
@immutable
final class ScanOutcomeModel {
  const new({
    this.added = const [],
    this.open,
    this.code,
    this.searchByName = false,
  });

  /// Sale: products to add, in scan order.
  final List<ScannedLineModel> added;

  /// Catalog: the product to open.
  final ProductModel? open;

  /// Barcode field: the code that was read.
  final String? code;

  /// The worker chose "بحث بالاسم": focus the screen's search field.
  final bool searchByName;

  bool get isEmpty =>
      added.isEmpty && open == null && code == null && !searchByName;
}
