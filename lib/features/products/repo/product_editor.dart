import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// Changes a saved product (admin): its barcodes, units, recognition
/// texts and counted stock. A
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

  /// Replaces the whole list of units (base first; empty: no units). The
  /// base unit's prices and barcode stay the product's own, and discounts
  /// are never sent (an admin may not set one).
  ///
  /// `base_unit_locked` when the base unit changes while there is stock;
  /// `validation_failed` with keys like `units.1.barcode`.
  Future<ApiResult<ProductModel>> setUnits(
    int productId,
    List<UnitDefinition> units,
  );

  /// Replaces the whole list of recognition texts (empty: none), so the
  /// caller reads [latest] first when it only adds. The answer's
  /// `warnings` say what the server noticed; the texts are saved anyway.
  Future<ApiResult<ProductModel>> setRecognitionTexts(
    int productId,
    List<String> texts,
  );

  /// Adds [difference] (negative: takes away; never 0), in the base unit,
  /// with [note] as the reason. Answers the product's new quantity.
  Future<ApiResult<int>> adjustStock(
    int productId, {
    required int difference,
    required String note,
  });
}
