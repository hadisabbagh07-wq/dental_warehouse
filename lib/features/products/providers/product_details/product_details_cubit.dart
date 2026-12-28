import 'dart:async';

import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/connection/connection_service.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_state.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One product's details. The product carries its category (and parent)
/// and the four server prices; the page shows the ones of its price group.
/// There is no cost price for any role. It follows the connection: back
/// online, the product is read again.
class ProductDetailsCubit extends Cubit<ProductDetailsState> {
  new(this._reader, this._connection, this.id)
    : super(const ProductDetailsState.initial()) {
    _subscription = _connection.changes.listen((connected) {
      if (connected) {
        unawaited(refresh());
      } else if (state case final ProductDetailsSuccess s) {
        emit(s.copyWith(connected: false));
      }
    });
  }

  final CatalogReader _reader;
  final ConnectionService _connection;
  final int id;
  late final StreamSubscription<bool> _subscription;

  /// Shows [product] as a change just saved it.
  void show(ProductModel product) {
    if (state case final ProductDetailsSuccess s) {
      emit(s.copyWith(product: product));
    }
  }

  /// Reads the product again and keeps the one shown until the answer
  /// comes, or when there is none.
  Future<void> refresh() async {
    final result = await _reader.product(id);
    final connected = await _connection.isConnected();
    if (isClosed) return;
    if (result case Success(:final data)) {
      emit(ProductDetailsState.success(product: data, connected: connected));
    }
  }

  /// Loads (or retries) the product.
  Future<void> load() async {
    emit(const ProductDetailsState.loading());
    final result = await _reader.product(id);
    final connected = await _connection.isConnected();
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => ProductDetailsState.success(
        product: data,
        connected: connected,
      ),
      Failure(:final error) when error.type == ApiErrorType.notFound =>
        const ProductDetailsState.notFound(),
      Failure(:final error) => ProductDetailsState.failure(error),
    });
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return await super.close();
  }
}
