import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';

/// Refuses every barcode and stock change with [error].
final class RefusingEditor implements ProductEditor {
  new(this.product, this.error);

  final ProductModel product;
  final ApiError error;

  @override
  Future<ApiResult<ProductModel>> latest(int productId) async =>
      Success(product);

  @override
  Future<ApiResult<ProductModel>> setBarcode(
    int productId,
    String? barcode, {
    int? unitId,
  }) async => Failure(error);

  @override
  Future<ApiResult<ProductModel>> setUnits(
    int productId,
    List<UnitDefinition> units,
  ) async => Failure(error);

  @override
  Future<ApiResult<ProductModel>> setRecognitionTexts(
    int productId,
    List<String> texts,
  ) async => Failure(error);

  @override
  Future<ApiResult<int>> adjustStock(
    int productId, {
    required int difference,
    required String note,
  }) async => Failure(error);
}
