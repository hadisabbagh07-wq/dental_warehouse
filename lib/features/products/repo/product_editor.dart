import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// Changes a saved product (admin): its barcodes and its counted stock. A
/// worker gets `403 forbidden`; nothing is retried automatically (a stock
/// change sent twice would count twice).
abstract interface class ProductEditor {
  /// The product as the server has it now. Unlike `CatalogReader.product`
  /// it never answers from the device, and an inactive product is answered.
  Future<ApiResult<ProductModel>> latest(int productId);

  /// Sets the barcode of the product, or of its unit [unitId]
  /// (`ProductUnitModel.unitId`); null removes it. `422` when it is already
  /// used; `notFound` when the product no longer has that unit.
  Future<ApiResult<ProductModel>> setBarcode(
    int productId,
    String? barcode, {
    int? unitId,
  });

  /// Adds [difference] (negative: takes away; never 0), in the base unit,
  /// with [note] as the reason. Answers the product's new quantity.
  Future<ApiResult<int>> adjustStock(
    int productId, {
    required int difference,
    required String note,
  });
}
