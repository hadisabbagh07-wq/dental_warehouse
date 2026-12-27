import 'package:dental_warehouse/core/data/models/product_image_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/providers/product_photos/product_photos_state.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/product_photos_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/product_photos/product_photos_state.dart';

/// The photos of a saved product: add, order, delete. Each change is saved
/// at once, one at a time; the page always shows the server's answer. A
/// failed change is never retried automatically and changes nothing here.
class ProductPhotosCubit extends Cubit<ProductPhotosState> {
  new(this._reader, this._repo, this._picker, this.id)
    : super(const ProductPhotosState.loading());

  final CatalogReader _reader;
  final ProductPhotosRepo _repo;
  final PhotoPicker _picker;
  final int id;

  Future<void> load() async {
    emit(const ProductPhotosState.loading());
    final result = await _reader.product(id);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => ProductPhotosState.ready(product: data),
      Failure(:final error) when error.type == ApiErrorType.notFound =>
        const ProductPhotosState.notFound(),
      Failure(:final error) => ProductPhotosState.failure(error),
    });
  }

  /// Takes one photo or chooses several, and uploads them after the current
  /// ones. More than there is room for: the first ones that fit are
  /// uploaded, with the reason.
  Future<void> add(PhotoSource source) async {
    final s = state;
    if (s is! ProductPhotosReady || s.busy) return;
    final room = ProductImageModel.maxPerProduct - s.product.images.length;
    if (room <= 0) return;
    final picked = await _picker.pick(source, limit: room);
    if (isClosed) return;
    switch (picked) {
      case PhotoPicked(:final photos):
        await _save(
          () => _repo.add(id, photos.take(room).toList()),
          note: photos.length > room ? PhotoError.tooMany : null,
        );
      case PhotoPickCancelled():
        return;
      case PhotoPickDenied():
        emit(s.copyWith(pickError: PhotoError.accessDenied, error: null));
      case PhotoPickFailed():
        emit(s.copyWith(pickError: PhotoError.failed, error: null));
    }
  }

  /// Moves the photo at [from] so that it ends at [to]; 0 is the main one.
  Future<void> move(int from, int to) async {
    final s = state;
    if (s is! ProductPhotosReady || from == to) return;
    final ids = [for (final image in s.product.orderedImages) image.id];
    ids.insert(to, ids.removeAt(from));
    await _save(() => _repo.arrange(id, ids));
  }

  Future<void> remove(int index) async {
    final s = state;
    if (s is! ProductPhotosReady) return;
    final image = s.product.orderedImages[index];
    await _save(() => _repo.delete(id, image.id));
  }

  Future<void> _save(
    Future<ApiResult<ProductModel>> Function() change, {
    String? note,
  }) async {
    final s = state;
    if (s is! ProductPhotosReady || s.busy) return;
    emit(s.copyWith(busy: true, pickError: null, error: null));
    final result = await change();
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => ProductPhotosState.ready(
        product: data,
        pickError: note,
      ),
      Failure(:final error) => s.copyWith(
        busy: false,
        pickError: null,
        error: error,
      ),
    });
  }
}
