import 'dart:async';

import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/discount_warning.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_state.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_scan_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/core/services/sale_draft/sale_draft_state.dart';

/// The sale as a server draft (CLAUDE.md §1): every change goes to the
/// server and the screen shows the draft it answers with. The device keeps
/// only the draft id ([SaleDraftIdStore]), so a restart reopens it.
///
/// Without a connection the sale turns read-only ([SaleDraftReady.offline])
/// until [reload] reaches the server again. Writes are never retried
/// automatically.
///
/// App-wide (a lazy singleton provided at the top): the sale screen and the
/// catalog change the same draft. It follows the signed-in seller: signing
/// out, or another seller signing in, forgets the draft shown here, and an
/// answer still on its way for the previous seller is dropped.
class SaleDraftCubit extends Cubit<SaleDraftState> {
  new(
    this._repo,
    this._ids, {
    required this._userId,
    Stream<int?> sellers = const Stream.empty(),
    this._catalog,
  }) : super(const SaleDraftState.none()) {
    _sellersSubscription = sellers.listen(_sellerChanged);
  }

  final SaleDraftRepo _repo;
  final SaleDraftIdStore _ids;

  /// Reads a line's list price for the discount warning ([priceWarningFor])
  /// and whether a refused product has any stock left.
  final CatalogReader? _catalog;

  /// The seller, null when signed out: one open draft per user on this
  /// device.
  int? _userId;
  late final StreamSubscription<int?> _sellersSubscription;

  /// The opening on its way, so two screens never open two drafts.
  Future<void>? _starting;

  /// [_starting] opens a new draft when none is kept.
  bool _creating = false;

  /// Goes up when the seller changes: see [_dropped].
  int _seller = 0;

  /// The answer to a request sent when [_seller] was [seller] is too late.
  bool _dropped(int seller) => isClosed || seller != _seller;

  void _sellerChanged(int? userId) {
    if (userId == _userId) return;
    _userId = userId;
    _seller++;
    _starting = null;
    emit(const SaleDraftState.none());
  }

  /// The sale screen opened: reads the draft shown again, or opens one.
  /// An expired sale waits for "فاتورة جديدة" ([start]).
  Future<void> open() async => switch (state) {
    SaleDraftReady(busy: true) => null,
    SaleDraftReady() => await reload(),
    SaleDraftExpired() => null,
    SaleDraftNone() ||
    SaleDraftStarting() ||
    SaleDraftFailure() => await start(),
  };

  /// Shows the draft kept on this device, if there is one. Never opens a
  /// new draft.
  Future<void> resume() async {
    final userId = _userId;
    if (userId == null || _ids.read(userId) == null) return;
    if (_starting != null) return;
    if (state is SaleDraftNone || state is SaleDraftFailure) {
      await _run(create: false);
    }
  }

  /// After the connection returned: reads the draft shown, or the one kept
  /// on this device, again. Never opens a new draft.
  Future<void> refresh() async {
    await idle();
    if (state is SaleDraftReady) return await reload();
    await resume();
    // Nothing to read: the failure is over, the next product tries again.
    if (state is SaleDraftFailure && !_kept) emit(const SaleDraftState.none());
  }

  bool get _kept => switch (_userId) {
    final userId? => _ids.read(userId) != null,
    null => false,
  };

  /// Waits until no request of this draft is on its way.
  Future<void> idle() async {
    while (!isClosed && _isWorking(state)) {
      await stream.firstWhere((s) => !_isWorking(s), orElse: () => state);
    }
  }

  static bool _isWorking(SaleDraftState s) => switch (s) {
    SaleDraftReady(:final busy) => busy,
    SaleDraftStarting() => true,
    SaleDraftNone() || SaleDraftExpired() || SaleDraftFailure() => false,
  };

  /// Reopens this seller's draft, or opens a new one when there is none
  /// (or the kept one is already finalized). A kept draft the server no
  /// longer has ends in [SaleDraftExpired]; calling this again opens a new
  /// one.
  Future<void> start() async {
    if (_starting case final running?) {
      final creating = _creating;
      await running;
      // Only looking for the kept draft: open a new one when it found none.
      if (creating || state is SaleDraftReady || state is SaleDraftExpired) {
        return;
      }
    }
    await _run(create: true);
  }

  Future<void> _run({required bool create}) {
    _creating = create;
    final opening = _start(create: create);
    _starting = opening;
    return opening.whenComplete(() {
      if (identical(_starting, opening)) _starting = null;
    });
  }

  Future<void> _start({required bool create}) async {
    final userId = _userId;
    if (userId == null) return;
    final seller = _seller;
    emit(const SaleDraftState.starting());
    if (_ids.read(userId) case final id?) {
      final kept = await _repo.draft(id);
      if (_dropped(seller)) return;
      switch (kept) {
        case Success(:final data) when data.isDraft:
          emit(SaleDraftState.ready(invoice: data));
          return;
        case Failure(:final error) when error.isOffline:
          emit(SaleDraftState.failure(error));
          return;
        case Success() || Failure():
          await _ids.clear(userId);
          if (_dropped(seller)) return;
          if (_isGone(kept)) return emit(const SaleDraftState.expired());
      }
    }
    if (create) return await _openNew();
    emit(const SaleDraftState.none());
  }

  /// The draft expired or was cancelled, on this device or elsewhere.
  static bool _isGone(ApiResult<InvoiceModel> draft) => switch (draft) {
    Success(:final data) => data.status == InvoiceStatus.cancelled,
    Failure(:final error) => error.type == ApiErrorType.notFound,
  };

  Future<void> _expire() async {
    final seller = _seller;
    await _forget();
    if (!_dropped(seller)) emit(const SaleDraftState.expired());
  }

  /// Reads the draft again, for example after being offline. A draft that
  /// is gone has expired; one already finalized makes way for a new one.
  Future<void> reload() async {
    final s = state;
    if (s is! SaleDraftReady) return await start();
    final seller = _seller;
    emit(s.copyWith(busy: true));
    final result = await _repo.draft(s.invoice.id);
    if (_dropped(seller)) return;
    if (_isGone(result)) return await _expire();
    if (result case Success(:final data) when !data.isDraft) {
      return await start();
    }
    _answer(result, SaleAction.add, s.copyWith(soldOut: const {}));
  }

  /// Makes the open draft [id] the current sale, from the drafts list. It is
  /// read first: when that fails the current sale stays, and the answer
  /// says why (`draft_not_found` when it is no longer a draft). The sale
  /// open before stays on the server until it expires.
  Future<ApiError?> switchTo(int id) async {
    await idle();
    if (state case SaleDraftReady(:final invoice) when invoice.id == id) {
      return null;
    }
    final seller = _seller;
    final result = await _repo.draft(id);
    // A change sent meanwhile belongs to the sale open before.
    await idle();
    final userId = _userId;
    if (_dropped(seller) || userId == null) return null;
    switch (result) {
      case Success(:final data) when data.isDraft:
        emit(SaleDraftState.ready(invoice: data));
        await _ids.save(userId, id);
        return null;
      case Success():
        return _gone;
      case Failure(:final error):
        return _isGone(result) ? _gone : error;
    }
  }

  static const _gone = ApiError(
    ApiErrorType.notFound,
    code: ApiCodes.draftNotFound,
  );

  /// Adds [quantity] of a product; a product already on the sale gets the
  /// quantity added to its line. A new line starts on [tier]; it is sent only
  /// when it is not the first price, which the server starts on.
  ///
  /// [unit] is the unit sold (null: a product without units); each unit of a
  /// product has its own line.
  Future<void> addProduct(
    int productId, {
    int quantity = 1,
    PriceTier? tier,
    ProductUnitModel? unit,
  }) {
    final s = state;
    if (s is SaleDraftReady) {
      for (final item in s.invoice.items) {
        if (item.sells(productId, unit)) {
          return setQuantity(item.id, item.quantity + quantity);
        }
      }
    }
    return _change(
      SaleAction.add,
      (id) => _repo.addItem(
        id,
        AddItemRequest.product(
          productId,
          quantity: quantity,
          priceTier: tier == PriceTier.first ? null : tier,
          productUnitId: unit?.id,
        ),
      ),
      productId: productId,
    );
  }

  /// Adds one of the product with this [barcode]; the server finds it. Null
  /// when nothing was sent or the server refused ([SaleDraftReady.error]).
  Future<SaleScanModel?> scan(String barcode) async {
    SaleScanModel? answer;
    await _change(SaleAction.add, (id) async {
      switch (await _repo.scan(id, barcode)) {
        case Success(:final data):
          answer = data;
          return Success(data.invoice);
        case Failure(:final error):
          return Failure(error);
      }
    }, barcode: barcode);
    return answer;
  }

  /// Adds one of the product the seller picked for the scan [scanId]. A line
  /// already on the sale keeps its price. A scan handled before changes
  /// nothing: the draft is read again.
  Future<void> confirmScan(
    int scanId,
    int productId, {
    PriceTier? tier,
    ProductUnitModel? unit,
  }) async {
    final s = state;
    if (s is! SaleDraftReady) return;
    final line = s.invoice.items
        .where((i) => i.sells(productId, unit))
        .firstOrNull;
    await _change(
      SaleAction.add,
      (id) => _repo.confirmScan(
        id,
        scanId,
        ConfirmScanRequest(
          productId: productId,
          priceTier: line?.priceTier ?? tier ?? PriceTier.first,
          productUnitId: unit?.id,
        ),
      ),
      productId: productId,
    );
    if (state case SaleDraftReady(
      error: ApiError(code: ApiCodes.scanAlreadyHandled),
    )) {
      dismissError();
      await reload();
    }
  }

  Future<void> setQuantity(int itemId, int quantity) => _change(
    SaleAction.quantity,
    (id) => _repo.changeQuantity(id, itemId, quantity),
    productId: _productOf(itemId),
  );

  Future<void> removeItem(int itemId) => _change(
    SaleAction.remove,
    (id) => _repo.removeItem(id, itemId),
    productId: _productOf(itemId),
  );

  InvoiceItemModel? _lineOf(int itemId) => switch (state) {
    SaleDraftReady(:final invoice) =>
      invoice.items.where((i) => i.id == itemId).firstOrNull,
    _ => null,
  };

  int? _productOf(int itemId) => _lineOf(itemId)?.productId;

  /// Never changes the prices. `price_tier` is left out on purpose: the
  /// server moves every line to a tier it is sent (ADR-0008).
  Future<void> setCustomer(CustomerModel customer) => _change(
    SaleAction.customer,
    (id) => _repo.update(id, UpdateDraftRequest(customerId: customer.id.value)),
  );

  /// Sells one line at its other price ("طبيب" ↔ "طالب"…).
  ///
  /// After `unit_changed` (the unit was edited in the dashboard since the
  /// line was added) the seller has read why; doing it again sends the unit
  /// along, and the line takes it as it is now.
  Future<void> setLineTier(int itemId, PriceTier tier) async {
    final unit = _changedUnits.contains(itemId)
        ? _lineOf(itemId)?.productUnitId
        : null;
    await _change(
      SaleAction.tier,
      (id) => _repo.changeLineTier(id, itemId, tier, productUnitId: unit),
    );
    if (state case SaleDraftReady(:final error)) {
      error?.code == ApiCodes.unitChanged
          ? _changedUnits.add(itemId)
          : _changedUnits.remove(itemId);
    }
  }

  /// Lines the server answered `unit_changed` for.
  final _changedUnits = <int>{};

  /// Sells one line in another unit of its product, at that unit's list
  /// price. A unit with a line of its own is refused
  /// (`unit_already_in_invoice`): the seller changes that line instead.
  Future<void> setLineUnit(int itemId, ProductUnitModel unit) => _change(
    SaleAction.unit,
    (id) => _repo.changeLineUnit(id, itemId, unit.id),
    productId: _productOf(itemId),
  );

  /// The product of a line as it is now, to choose another unit from. Null
  /// when it cannot be read: the reason is shown like a refused change.
  Future<ProductModel?> productOf(int itemId) async {
    final s = state;
    final productId = _productOf(itemId);
    final catalog = _catalog;
    if (s is! SaleDraftReady || !s.canEdit) return null;
    if (productId == null || catalog == null) return null;
    final seller = _seller;
    emit(s.copyWith(busy: true, error: null, failedAction: null));
    final result = await catalog.product(productId);
    if (_dropped(seller)) return null;
    _answer(result, SaleAction.unit, s);
    return result.dataOrNull;
  }

  /// What to tell the admin before [price] becomes [item]'s unit price
  /// ([priceWarning]); null sends it at once. The list price and the lowest
  /// price come from the product (`GET /products/{id}`, the cached catalog
  /// offline): invoice lines carry neither. When it cannot be read the
  /// answer is null: the server still decides.
  Future<PriceWarning?> priceWarningFor(
    InvoiceItemModel item,
    MoneyValue price,
  ) async {
    final tier = item.priceTier;
    final catalog = _catalog;
    if (tier == null || catalog == null) return null;
    return switch (await catalog.product(item.productId)) {
      Success(:final data) => switch (data.unit(item.productUnitId)) {
        final unit? => priceWarning(
          list: unit.prices.of(tier).inCurrency(price.currency),
          min: unit.minPrices.of(tier)?.inCurrency(price.currency),
          maxPercent: unit.maxDiscountPercent(tier),
          price: price,
        ),
        // Sold in a unit the product no longer has: only the server knows.
        null when item.unitFactor != 1 => null,
        null => priceWarning(
          list: data.prices.of(tier).inCurrency(price.currency),
          min: data.minPrices.of(tier)?.inCurrency(price.currency),
          maxPercent: data.maxDiscountPercent(tier),
          price: price,
        ),
      },
      Failure() => null,
    };
  }

  /// The unit price of one line for this sale, in the price's currency.
  Future<void> setPrice(int itemId, MoneyValue price) => _change(
    SaleAction.price,
    (id) => _repo.editPrices(
      id,
      EditPricesRequest(
        currency: MoneyCurrency.of(price.currency),
        items: [EditedPriceRequest(id: itemId, adjustedUnitPrice: price)],
      ),
    ),
  );

  /// "فاتورة جديدة": cancels this draft on the server, with the seller's
  /// [reason] when they gave one, then opens a new one.
  Future<void> discardAndStartNew({String? reason}) async {
    final s = state;
    if (s is! SaleDraftReady || !s.canEdit) return;
    final seller = _seller;
    emit(s.copyWith(busy: true, error: null, failedAction: null));
    final result = await _repo.cancel(s.invoice.id, reason: reason);
    if (_dropped(seller)) return;
    switch (result) {
      case Success():
      // Already gone: there is nothing left to cancel.
      case Failure(error: ApiError(code: ApiCodes.draftNotFound)):
        await _forget();
        await _openNew();
      case Failure(:final error):
        _answer(result, SaleAction.cancel, s, error: error);
    }
  }

  /// The draft was finalized: it is no longer this device's open sale.
  Future<void> finished() async {
    final seller = _seller;
    await _forget();
    if (!_dropped(seller)) emit(const SaleDraftState.none());
  }

  Future<void> _forget() async {
    if (_userId case final userId?) await _ids.clear(userId);
  }

  void dismissError() {
    if (state case final SaleDraftReady s) {
      emit(s.copyWith(error: null, failedAction: null));
    }
  }

  Future<void> _openNew() async {
    final userId = _userId;
    if (userId == null) return;
    final seller = _seller;
    final result = await _repo.open(
      const OpenDraftRequest(priceTier: PriceTier.first),
    );
    if (_dropped(seller)) return;
    switch (result) {
      case Success(:final data):
        await _ids.save(userId, data.id);
        if (!_dropped(seller)) emit(SaleDraftState.ready(invoice: data));
      case Failure(:final error):
        emit(SaleDraftState.failure(error));
    }
  }

  /// Sends one change. [productId] (or its [barcode]) is the product whose
  /// stock the change needs: see [_nothingLeft].
  Future<void> _change(
    SaleAction action,
    Future<ApiResult<InvoiceModel>> Function(int draftId) send, {
    int? productId,
    String? barcode,
  }) async {
    final s = state;
    if (s is! SaleDraftReady || !s.canEdit) return;
    final seller = _seller;
    emit(s.copyWith(busy: true, error: null, failedAction: null));
    final result = await send(s.invoice.id);
    if (_dropped(seller)) return;
    if (result case Failure(:final error)
        when error.code == ApiCodes.draftNotFound) {
      return await _expire();
    }
    if (result case Failure(:final error)
        when error.code == ApiCodes.insufficientStock) {
      final soldOut = await _nothingLeft(productId, barcode);
      if (_dropped(seller)) return;
      if (soldOut != null) {
        return _answer(
          Failure(
            ApiError(
              error.type,
              statusCode: error.statusCode,
              code: ApiCodes.soldOut,
            ),
          ),
          action,
          s.copyWith(soldOut: {...s.soldOut, soldOut}),
        );
      }
    }
    _answer(
      result,
      action,
      result is Success && productId != null
          ? s.copyWith(soldOut: {...s.soldOut}..remove(productId))
          : s,
    );
  }

  /// The refused product when its stock is zero now: "نفدت الكمية" instead
  /// of "more than is in stock". Null when some is left or it is not known.
  Future<int?> _nothingLeft(int? productId, String? barcode) async {
    final catalog = _catalog;
    if (catalog == null) return null;
    final ApiResult<ProductModel> read;
    if (productId != null) {
      read = await catalog.product(productId);
    } else if (barcode != null) {
      read = await catalog.byCode(barcode);
    } else {
      return null;
    }
    return switch (read) {
      Success(:final data) when data.stockQuantity <= 0 => data.id,
      Success() || Failure() => null,
    };
  }

  void _answer(
    ApiResult<Object?> result,
    SaleAction action,
    SaleDraftReady before, {
    ApiError? error,
  }) {
    emit(switch (result) {
      Success(:final InvoiceModel data) => before.copyWith(
        invoice: data,
        busy: false,
        offline: false,
        error: null,
        failedAction: null,
      ),
      Success() => before.copyWith(busy: false),
      Failure(:final error) => before.copyWith(
        busy: false,
        offline: error.isOffline,
        error: error,
        failedAction: action,
      ),
    });
  }

  @override
  Future<void> close() async {
    await _sellersSubscription.cancel();
    await super.close();
  }
}
