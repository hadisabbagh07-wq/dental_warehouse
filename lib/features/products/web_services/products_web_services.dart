import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_response_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_envelope_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_list_response_model.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'products_web_services.g.dart';

/// Laravel catalog endpoints (docs/api_contract.md). Null parameters are
/// left out of the query; lists go as `category[]=1&category[]=2`.
@RestApi()
abstract class ProductsWebServices {
  factory(Dio dio) = _ProductsWebServices;

  @GET(EndPoints.products)
  Future<ProductListResponseModel> list({
    @Query('q') String? query,
    @Query('category[]') List<int>? categories,
    @Query('brand[]') List<int>? brands,
    @Query('stock[]') List<String>? stock,
    @Query('barcode') String? barcode,
    @Query('page') int page = 1,
  });

  @GET(EndPoints.product)
  Future<ProductEnvelopeModel> get(@Path('id') int id);

  /// [code] is a `ProductCode.value`. A query parameter, not a path
  /// segment, so any scanned text (spaces, `/`) arrives intact.
  @GET(EndPoints.productByCode)
  Future<ProductEnvelopeModel> byCode(@Query('code') String code);

  @GET(EndPoints.catalogFilters)
  Future<CatalogFiltersResponseModel> filters();
}
