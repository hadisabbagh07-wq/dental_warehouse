import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/data/models/product_search_item_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_row_model.dart';
import 'package:dental_warehouse/features/products/data/models/stock_movement_model.dart';
import 'package:dental_warehouse/features/products/data/models/unit_model.dart';
import 'package:dental_warehouse/features/products/data/requests/stock_adjustment_request.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'catalog_web_services.g.dart';

/// Laravel catalog endpoints (docs/api_contract.md, ADR-0005). Admins add
/// products and change their photos, barcodes and stock; everything else is
/// read only.
@RestApi()
abstract class CatalogWebServices {
  factory(Dio dio) = _CatalogWebServices;

  /// [query] is `ProductsQueryRequest.toJson()`.
  @GET(EndPoints.products)
  Future<BaseResponse<PageData<ProductRowModel>>> products(
    @Queries() Map<String, dynamic> query,
  );

  /// The type-ahead: a plain list, one price each, no category.
  @GET(EndPoints.productsSearch)
  Future<BaseResponse<List<ProductSearchItemModel>>> search(
    @Query('q') String q, {
    @Query('limit') int? limit,
    @Query('price_tier') String? priceTier,
  });

  @GET(EndPoints.product)
  Future<BaseResponse<ProductModel>> product(@Path('id') int id);

  /// [code] must already be URL-encoded (one path segment).
  @GET(EndPoints.productByBarcode)
  Future<BaseResponse<ProductModel>> byBarcode(@Path('code') String code);

  /// `POST /products` (admin), `multipart/form-data`: the fields of
  /// `CreateProductRequest.toFields()` and the photos as `images[]`.
  @POST(EndPoints.products)
  @MultiPart()
  Future<BaseResponse<ProductModel>> create(
    @Body() FormData body,
    @DioOptions() Options options,
  );

  /// Adds photos after the current ones (admin): `images[]` with
  /// `_method=PATCH`.
  @POST(EndPoints.product)
  @MultiPart()
  Future<BaseResponse<ProductModel>> addImages(
    @Path('id') int id,
    @Body() FormData body,
    @DioOptions() Options options,
  );

  /// Changes only the fields in [body] (admin).
  @PATCH(EndPoints.product)
  Future<BaseResponse<ProductModel>> update(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @POST(EndPoints.productStock)
  Future<BaseResponse<StockMovementModel>> adjustStock(
    @Path('id') int id,
    @Body() StockAdjustmentRequest body,
  );

  /// `{order, primary_id}`: every photo's id in the new order (admin).
  @PATCH(EndPoints.productImages)
  Future<BaseResponse<ProductModel>> arrangeImages(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @DELETE(EndPoints.productImage)
  Future<BaseResponse<ProductModel>> deleteImage(
    @Path('id') int id,
    @Path('imageId') int imageId,
  );

  @GET(EndPoints.units)
  Future<BaseResponse<List<UnitModel>>> units();

  @GET(EndPoints.categories)
  Future<BaseResponse<List<CategoryTreeModel>>> categoryTree({
    @Query('tree') int tree = 1,
  });
}
