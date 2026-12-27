import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';

/// The photos of a saved product (admin). Every call answers the product as
/// the server now has it. A worker gets `403 forbidden`; nothing is retried
/// automatically (an upload sent twice would add the photos twice).
abstract interface class ProductPhotosRepo {
  /// Adds [photos] after the current ones, 6 in total (`422` past that).
  Future<ApiResult<ProductModel>> add(int productId, List<PickedPhoto> photos);

  /// Puts the photos in the order of [imageIds], which lists every photo of
  /// the product. The first becomes the main one.
  Future<ApiResult<ProductModel>> arrange(int productId, List<int> imageIds);

  /// Deletes one photo. After the main one, the next is the main one.
  Future<ApiResult<ProductModel>> delete(int productId, int imageId);
}
