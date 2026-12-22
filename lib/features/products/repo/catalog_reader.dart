import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/products/data/models/products_page_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';

/// Reads the Laravel catalog (ADR-0005). Every role; read only.
///
/// Inactive products (`is_active: false`) never come out of it: lists skip
/// them, and [product] / [byCode] answer `product_not_found`. When the
/// network is down, the products and categories last seen online answer
/// (`cachedAt` set on pages).
abstract interface class CatalogReader {
  Future<ApiResult<ProductsPageModel>> products(ProductsQueryRequest query);

  /// The type-ahead (`GET /products/search?q=&limit=&price_tier=`): name, product code
  /// and barcode, in the server's order, at most [limit], inactive
  /// products left out. Each hit is the cached product when the device has
  /// it ([KnownProductHit]), otherwise the search result
  /// ([SearchOnlyHit]). Offline, the cached catalog answers with
  /// `cachedAt` set. [tier] is the one price a search result
  /// carries. A blank [text] answers no hits without a request
  /// (the server would answer `422`).
  Future<ApiResult<ProductHitsModel>> search(
    String text, {
    int limit = 20,
    PriceTier tier = PriceTier.first,
  });

  /// `ApiErrorType.notFound` when the product does not exist or is inactive.
  Future<ApiResult<ProductModel>> product(int id);

  /// The product whose barcode or product code is [code]
  /// (`GET /products/barcode/{code}`). A blank [code] is a misread: it fails
  /// with [misreadError] without a request.
  Future<ApiResult<ProductModel>> byCode(String code);

  /// Main categories with their subcategories.
  Future<ApiResult<List<CategoryTreeModel>>> categories();

  /// Manufacturer filter options, built from the cached catalog until
  /// Laravel adds an endpoint (ADR-0005, question 9). Never fails.
  Future<List<String>> manufacturers();

  /// No product has this code, or it is inactive.
  static const notFoundError = ApiError(
    ApiErrorType.notFound,
    statusCode: 404,
    code: ApiCodes.productNotFound,
  );

  /// A scan that cannot be a code (blank).
  static const misreadError = ApiError(
    ApiErrorType.validation,
    code: ApiCodes.misreadCode,
  );
}
