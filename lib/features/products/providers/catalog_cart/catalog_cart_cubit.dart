import 'dart:async';

import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/connection/connection_service.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog_cart/catalog_cart_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/catalog_cart/catalog_cart_state.dart';

/// Adds products to the open sale from the catalog. The draft itself
/// belongs to [SaleDraftCubit]; this cubit only queues what the seller
/// taps: one request at a time, and several taps on one product become one
/// request with the last quantity.
///
/// Browsing never opens a draft: the first product added does. When the
/// draft expired the seller is told once, and the next product opens one.
class CatalogCartCubit extends Cubit<CatalogCartState> {
  new(this._sale, this._connection) : super(_from(_sale.state)) {
    _saleSubscription = _sale.stream.listen((s) => _emit(_follow(state, s)));
    _connectionSubscription = _connection.changes.listen(
      (connected) => unawaited(_connectionChanged(connected: connected)),
    );
  }

  final SaleDraftCubit _sale;
  final ConnectionService _connection;
  late final StreamSubscription<SaleDraftState> _saleSubscription;
  late final StreamSubscription<bool> _connectionSubscription;
  bool _sending = false;

  /// Shows a draft left open earlier, without opening a new one.
  Future<void> load() async {
    final connected = await _connection.isConnected();
    _emit(state.copyWith(connected: connected));
    if (connected) await _sale.resume();
  }

  /// Reads the draft again; editing returns once the server answers.
  Future<void> reconnect() async {
    await _sale.refresh();
    final connected = await _connection.isConnected();
    _emit(_follow(state, _sale.state).copyWith(connected: connected));
  }

  Future<void> _connectionChanged({required bool connected}) async {
    if (connected) return await reconnect();
    _emit(state.copyWith(connected: false));
  }

  /// The seller's new quantity for [product] in [unit] (null: a product
  /// without units); 0 takes that line off the invoice.
  Future<void> setQuantity(
    ProductModel product,
    int quantity, {
    ProductUnitModel? unit,
  }) async {
    if (!state.canEdit || quantity < 0) return;
    final key = cartKeyOf(product.id, unit);
    _emit(state.copyWith(wanted: {...state.wanted, key: quantity}));
    _tapped[key] = (product: product, unit: unit);
    if (_sending) return;
    _sending = true;
    while (!isClosed && state.wanted.isNotEmpty) {
      final MapEntry(:key, :value) = state.wanted.entries.first;
      await _send(key, value);
    }
    _sending = false;
  }

  /// The seller tapped the grey "+" of a product with no stock: say why.
  void tellSoldOut() {
    // The same notice twice in a row must be told twice.
    _emit(state.copyWith(notice: null));
    _emit(
      state.copyWith(
        notice: const CatalogCartNotice.refused(
          ApiError(ApiErrorType.validation, code: ApiCodes.soldOut),
          SaleAction.add,
        ),
      ),
    );
  }

  /// What the seller tapped: the name for the "added" notice and the
  /// price a new line starts on.
  final _tapped = <CartKey, ({ProductModel product, ProductUnitModel? unit})>{};

  Future<void> _send(CartKey key, int quantity) async {
    final (:product, :unit) = _tapped[key]!;
    await _sale.idle();
    if (isClosed) return;
    if (_sale.state is! SaleDraftReady) await _sale.start();
    if (isClosed) return;
    final before = _sale.state;
    if (before is! SaleDraftReady) {
      // The seller signed out, or the draft could not be opened.
      return _emit(
        _follow(state, before).copyWith(
          wanted: const {},
          notice: switch (before) {
            SaleDraftFailure(:final error) => CatalogCartNotice.refused(
              error,
              SaleAction.add,
            ),
            SaleDraftExpired() => const CatalogCartNotice.refused(
              _expired,
              SaleAction.add,
            ),
            _ => null,
          },
        ),
      );
    }
    final line = _follow(state, before).lineOf(key.product, unit);
    if (quantity == (line?.quantity ?? 0)) {
      return _emit(_follow(state, before).copyWith(wanted: _without(key)));
    }
    // The same notice twice in a row must be told twice.
    _emit(state.copyWith(notice: null));
    final action = switch (line) {
      null => SaleAction.add,
      _ when quantity == 0 => SaleAction.remove,
      _ => SaleAction.quantity,
    };
    await switch (line) {
      null => _sale.addProduct(
        key.product,
        quantity: quantity,
        tier: unit == null ? product.startTier : unit.startTier,
        unit: unit,
      ),
      final line when quantity == 0 => _sale.removeItem(line.id),
      final line => _sale.setQuantity(line.id, quantity),
    };
    if (isClosed) return;
    final after = _sale.state;
    final refused = _refusal(after);
    final next = _follow(state, after);
    if (refused != null) {
      // Back to the server's quantity. A refusal is the catalog's to tell;
      // being offline stays on the draft, for the sale screen too.
      if (after case SaleDraftReady(offline: false)) _sale.dismissError();
      return _emit(
        next.copyWith(
          wanted: next.draftOffline ? const {} : _without(key),
          notice: CatalogCartNotice.refused(refused, action),
        ),
      );
    }
    _emit(
      next.copyWith(
        // A tap that came meanwhile keeps its quantity for the next turn.
        wanted: state.wanted[key] == quantity ? _without(key) : state.wanted,
        notice: line == null
            ? CatalogCartNotice.added(product.name, unit: unit?.name)
            : null,
      ),
    );
  }

  static const _expired = ApiError(
    ApiErrorType.notFound,
    code: ApiCodes.draftNotFound,
  );

  /// Why the change did not happen; null when it did.
  static ApiError? _refusal(SaleDraftState after) => switch (after) {
    SaleDraftReady(:final error?) => error,
    SaleDraftFailure(:final error) => error,
    SaleDraftExpired() => _expired,
    SaleDraftReady() || SaleDraftNone() || SaleDraftStarting() => null,
  };

  Map<CartKey, int> _without(CartKey key) => {
    for (final e in state.wanted.entries)
      if (e.key != key) e.key: e.value,
  };

  static CatalogCartState _from(SaleDraftState sale) =>
      _follow(const CatalogCartState(), sale);

  static CatalogCartState _follow(CatalogCartState cart, SaleDraftState sale) =>
      switch (sale) {
        SaleDraftReady(:final invoice, :final offline, :final soldOut) =>
          cart.copyWith(
            invoice: invoice,
            draftOffline: offline,
            soldOut: soldOut,
          ),
        SaleDraftFailure(:final error) => cart.copyWith(
          invoice: null,
          draftOffline: error.isOffline,
        ),
        SaleDraftNone() ||
        SaleDraftExpired() => cart.copyWith(invoice: null, draftOffline: false),
        SaleDraftStarting() => cart,
      };

  void _emit(CatalogCartState next) {
    if (!isClosed) emit(next);
  }

  @override
  Future<void> close() async {
    await _saleSubscription.cancel();
    await _connectionSubscription.cancel();
    await super.close();
  }
}
