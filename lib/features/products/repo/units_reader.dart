import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/unit_model.dart';

/// The units of measure a product's units can be made of.
abstract interface class UnitsReader {
  /// The active ones, in the server's order (`GET /units`).
  Future<ApiResult<List<UnitModel>>> units();
}
