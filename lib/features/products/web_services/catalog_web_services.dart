import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/data/models/product_search_item_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_row_model.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'catalog_web_services.g.dart';

/// Laravel catalog endpoints (docs/api_contract.md, ADR-0005). Admins add
/// products (`POST /products`); everything else is read only.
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
  /// `CreateProductRequest.toFields()`.
  @POST(EndPoints.products)
  @MultiPart()
  Future<BaseResponse<ProductModel>> create(@Body() FormData body);

  @GET(EndPoints.categories)
  Future<BaseResponse<List<CategoryTreeModel>>> categoryTree({
    @Query('tree') int tree = 1,
  });
}
