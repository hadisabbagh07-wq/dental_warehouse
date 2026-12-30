import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/products/data/requests/stock_adjustment_request.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';

/// [ProductEditor] over Laravel. Every product it reads or saves replaces
/// the one in [ProductsCache].
final class ProductEditorImpl implements ProductEditor {
  new(this._api, this._cache);

  final CatalogWebServices _api;
  final ProductsCache _cache;

  @override
  Future<ApiResult<ProductModel>> latest(int productId) =>
      _product(() => _api.product(productId));

  @override
  Future<ApiResult<ProductModel>> setBarcode(
    int productId,
    String? barcode, {
    int? unitId,
  }) async {
    if (unitId == null) {
      return await _product(() => _api.update(productId, {'barcode': barcode}));
    }
    // `units` replaces the whole list, so it is built from what the server
    // has now: a unit added in the dashboard meanwhile is not lost.
    final now = await latest(productId);
    if (now case Failure()) return now;
    final units = now.dataOrNull!.units;
    if (!units.any((u) => u.unitId == unitId)) {
      return const Failure(CatalogReader.notFoundError);
    }
    return await _product(
      () => _api.update(productId, {
        'units': [
          // A field left out stays as it is: prices and discounts are never
          // sent (an admin may not set a discount).
          for (final unit in units)
            {
              'unit_id': unit.unitId,
              'factor': unit.factor,
              'is_base': unit.isBase,
              if (unit.unitId == unitId) 'barcode': barcode,
            },
        ],
      }),
    );
  }

  @override
  Future<ApiResult<ProductModel>> setUnits(
    int productId,
    List<UnitDefinition> units,
  ) => _product(
    () => _api.update(productId, {
      'units': [
        for (final unit in units)
          {
            'unit_id': unit.unitId,
            'factor': unit.factor,
            'is_base': unit.isBase,
            if (!unit.isBase) ...{
              'first_price': amountJsonOrNull(unit.firstPrice),
              'second_price': amountJsonOrNull(unit.secondPrice),
              'barcode': unit.barcode,
            },
          },
      ],
    }),
  );

  @override
  Future<ApiResult<ProductModel>> setRecognitionTexts(
    int productId,
    List<String> texts,
  ) => _product(() => _api.update(productId, {RecognitionTexts.field: texts}));

  @override
  Future<ApiResult<int>> adjustStock(
    int productId, {
    required int difference,
    required String note,
  }) async => switch (await apiCall(
    () => _api.adjustStock(
      productId,
      StockAdjustmentRequest(quantity: difference, note: note),
    ),
  )) {
    Success(:final data) => Success(data.product.stockQuantity),
    Failure(:final error) => Failure(error),
  };

  Future<ApiResult<ProductModel>> _product(
    Future<BaseResponse<ProductModel>> Function() call,
  ) async {
    final result = await apiCall(call);
    if (result case Failure(:final error)) return Failure(error);
    final checked = await ErrorHandler.guard(
      () async => result.dataOrNull!..validate(),
    );
    if (checked case Success(:final data)) await _cache.saveProducts([data]);
    return checked;
  }
}
