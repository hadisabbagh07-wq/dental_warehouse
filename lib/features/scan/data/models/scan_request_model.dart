import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:meta/meta.dart';

/// Why the scanner was opened.
enum ScanPurpose {
  /// From the sale: the server adds one of every known code to the open
  /// sale at once; the scanner stays open for the next item (Phase 5
  /// decision D2).
  sale,

  /// From the catalog search: the first known code opens the product.
  catalog,

  /// From a barcode field: the first readable code goes into the field.
  /// Nothing is looked up.
  barcode,

  /// From a return: the first known code finds its line on the invoice.
  /// Nothing is returned by the scan itself (plan D8).
  returns,
}

/// What a screen passes to the `/scan` route as `extra`.
@immutable
final class ScanRequestModel {
  const new({required this.purpose});

  const new sale() : purpose = ScanPurpose.sale;

  const new catalog() : purpose = ScanPurpose.catalog;

  const new barcode() : purpose = ScanPurpose.barcode;

  const new returns() : purpose = ScanPurpose.returns;

  final ScanPurpose purpose;
}

/// What `/scan` returns when it closes. Closing without a result returns
/// null.
@immutable
final class ScanOutcomeModel {
  const new({
    this.open,
    this.code,
    this.searchByName = false,
    this.photoLines = const [],
  });

  /// Catalog and returns: the product that was found.
  final ProductModel? open;

  /// Barcode field: the code that was read.
  final String? code;

  /// The worker chose "بحث بالاسم": focus the screen's search field.
  final bool searchByName;

  /// With [searchByName] after a photo: the lines read from it.
  final List<String> photoLines;

  bool get isEmpty => open == null && code == null && !searchByName;
}
