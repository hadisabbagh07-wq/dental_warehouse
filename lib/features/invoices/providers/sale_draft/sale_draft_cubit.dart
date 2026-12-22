import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/discount_warning.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_state.dart';

/// The sale as a server draft (CLAUDE.md §1): every change goes to the
/// server and the screen shows the draft it answers with. The device keeps
/// only the draft id ([SaleDraftIdStore]), so a restart reopens it.
///
/// Without a connection the sale turns read-only ([SaleDraftReady.offline])
/// until [reload] reaches the server again. Writes are never retried
/// automatically.
class SaleDraftCubit extends Cubit<SaleDraftState> {
  new(this._repo, this._ids, {required this.userId, this._catalog})
    : super(const SaleDraftState.starting());

  final SaleDraftRepo _repo;
  final SaleDraftIdStore _ids;

  /// Reads a line's list price for the 25% warning ([largeDiscountFor]).
  final CatalogReader? _catalog;

  /// The seller: one open draft per user on this device.
  final int userId;

  /// Reopens this seller's draft, or opens a new one when there is none
  /// (or the kept one is gone or already finalized).
  Future<void> start() async {
    emit(const SaleDraftState.starting());
    if (_ids.read(userId) case final id?) {
      final kept = await _repo.draft(id);
      if (isClosed) return;
      switch (kept) {
        case Success(:final data) when data.isDraft:
          emit(SaleDraftState.ready(invoice: data));
          return;
        case Failure(:final error) when _isOffline(error):
          emit(SaleDraftState.failure(error));
          return;
        case Success() || Failure():
          await _ids.clear(userId);
      }
    }
    await _openNew();
  }

  /// Reads the draft again after being offline.
  Future<void> reload() async {
    final s = state;
    if (s is! SaleDraftReady) return await start();
    emit(s.copyWith(busy: true));
    final result = await _repo.draft(s.invoice.id);
    if (isClosed) return;
    _answer(result, SaleAction.add, s);
  }

  /// Adds [quantity] of a product; a product already on the sale gets the
  /// quantity added to its line.
  Future<void> addProduct(int productId, {int quantity = 1}) {
    final s = state;
    if (s is SaleDraftReady) {
      for (final item in s.invoice.items) {
        if (item.productId == productId) {
          return setQuantity(item.id, item.quantity + quantity);
        }
      }
    }
    return _change(
      SaleAction.add,
      (id) => _repo.addItem(
        id,
        AddItemRequest.product(productId, quantity: quantity),
      ),
    );
  }

  Future<void> setQuantity(int itemId, int quantity) => _change(
    SaleAction.quantity,
    (id) => _repo.changeQuantity(id, itemId, quantity),
  );

  Future<void> removeItem(int itemId) =>
      _change(SaleAction.remove, (id) => _repo.removeItem(id, itemId));

  /// Never changes the prices: v12 would otherwise move the invoice to the
  /// tier stored on the customer, so the current one is sent along.
  Future<void> setCustomer(CustomerModel customer) => _change(
    SaleAction.customer,
    (id) => _repo.update(
      id,
      UpdateDraftRequest(
        customerId: customer.id.value,
        priceTier: switch (state) {
          SaleDraftReady(:final invoice) => invoice.priceTier,
          _ => null,
        },
      ),
    ),
  );

  /// v12: sells the whole invoice at its other price. The server re-prices
  /// the lines still on their list price.
  Future<void> setInvoiceTier(PriceTier tier) => _change(
    SaleAction.tier,
    (id) => _repo.update(id, UpdateDraftRequest(priceTier: tier)),
  );

  /// Sells one line at its other price ("طبيب" ↔ "طالب"…), when the
  /// server prices each line (`InvoiceModel.hasLinePrices`).
  Future<void> setLineTier(int itemId, PriceTier tier) =>
      _change(SaleAction.tier, (id) => _repo.changeLineTier(id, itemId, tier));

  /// How far [price] lies below [item]'s list price for its current price
  /// name, in whole percent, when that is more than 25% ("خصم كبير");
  /// otherwise null. The list price comes from the product
  /// (`GET /products/{id}`, the cached catalog offline): invoice lines
  /// carry none. When it cannot be read the answer is null: the warning
  /// never blocks a sale.
  Future<int?> largeDiscountFor(InvoiceItemModel item, MoneyValue price) async {
    final tier = switch (state) {
      SaleDraftReady(:final invoice) => invoice.tierOf(item),
      _ => item.priceTier,
    };
    final catalog = _catalog;
    if (tier == null || catalog == null) return null;
    return switch (await catalog.product(item.productId)) {
      Success(:final data) => largeDiscountPercent(
        list: data.prices.of(tier).inCurrency(price.currency),
        price: price,
      ),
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

  /// "فاتورة جديدة": cancels this draft on the server, then opens a new one.
  Future<void> discardAndStartNew() async {
    final s = state;
    if (s is! SaleDraftReady || !s.canEdit) return;
    emit(s.copyWith(busy: true, error: null, failedAction: null));
    final result = await _repo.cancel(s.invoice.id);
    if (isClosed) return;
    switch (result) {
      case Success():
        await _ids.clear(userId);
        await _openNew();
      case Failure(:final error):
        _answer(result, SaleAction.cancel, s, error: error);
    }
  }

  /// The draft was finalized: it is no longer this device's open sale.
  Future<void> finished() => _ids.clear(userId);

  void dismissError() {
    if (state case final SaleDraftReady s) {
      emit(s.copyWith(error: null, failedAction: null));
    }
  }

  Future<void> _openNew() async {
    final result = await _repo.open(
      const OpenDraftRequest(priceTier: PriceTier.first),
    );
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        await _ids.save(userId, data.id);
        if (!isClosed) emit(SaleDraftState.ready(invoice: data));
      case Failure(:final error):
        emit(SaleDraftState.failure(error));
    }
  }

  Future<void> _change(
    SaleAction action,
    Future<ApiResult<InvoiceModel>> Function(int draftId) send,
  ) async {
    final s = state;
    if (s is! SaleDraftReady || !s.canEdit) return;
    emit(s.copyWith(busy: true, error: null, failedAction: null));
    final result = await send(s.invoice.id);
    if (isClosed) return;
    if (result case Failure(:final error)
        when error.code == ApiCodes.draftNotFound) {
      // The server dropped the draft (expired or cancelled elsewhere).
      await _ids.clear(userId);
      return await start();
    }
    _answer(result, action, s);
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
        offline: _isOffline(error),
        error: error,
        failedAction: action,
      ),
    });
  }

  static bool _isOffline(ApiError error) =>
      error.type == ApiErrorType.network || error.type == ApiErrorType.timeout;
}
