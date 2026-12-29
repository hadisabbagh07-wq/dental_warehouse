import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';

/// Asks the server who has each barcode of [units]. Answers the field errors
/// of the taken ones: `units.N.barcode` to
/// `[ProductDraftError.barcodeTaken, owner's name]`; empty when all are free.
///
/// A barcode already on [productId] itself is fine: the whole list of units
/// is replaced, so it only moves from one unit to another.
Future<ApiResult<Map<String, List<String>>>> takenUnitBarcodes(
  ProductsWriter writer,
  List<UnitDefinition> units, {
  int? productId,
}) async {
  final taken = <String, List<String>>{};
  for (final (i, unit) in units.indexed) {
    final barcode = unit.barcode;
    if (barcode == null) continue;
    switch (await writer.barcodeOwner(barcode)) {
      case Success(:final data):
        if (data == null || data.id == productId) continue;
        taken[UnitsDraft.fieldOf(i, UnitsDraft.barcodeField)] = [
          ProductDraftError.barcodeTaken,
          data.name,
        ];
      case Failure(:final error):
        return Failure(error);
    }
  }
  return Success(taken);
}
