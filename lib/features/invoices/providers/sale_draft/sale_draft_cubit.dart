import 'dart:math';

import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/idempotency_key.dart';
import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_rejection_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_store.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_state.dart';

/// The open sale of [user] on this device (D5). Every change is priced by
/// `InvoiceCalculator` and written to the [SaleDraftStore] at once, so a
/// restart restores it. The rate is locked when the draft starts (D3).
class SaleDraftCubit extends Cubit<SaleDraftState> {
  new(
    this._store,
    this._rates, {
    required this.user,
    required this.permissions,
    Random? random,
    DateTime Function()? clock,
    this._products,
  }) : _random = random ?? Random.secure(),
       _clock = clock ?? DateTime.now,
       super(const SaleDraftState.starting());

  final SaleDraftStore _store;
  final ExchangeRateRepo _rates;
  final UserId user;

  /// The signed-in user's permissions: the cost check runs only for users
  /// who hold the cost (`sellBelowCost` lifts it).
  final Set<Permission> permissions;
  final Random _random;
  final DateTime Function() _clock;

  /// Loads scanned products into this (old, app-priced) sale. Goes away
  /// with it when the sale moves to the server draft (PR 39).
  final ProductsReader? _products;

  /// Restores the saved draft, or starts a new one at the current rate.
  Future<void> start() async {
    final saved = _store.read(user);
    if (saved != null && _hasContent(saved)) {
      emit(_ready(saved, restored: true));
      return;
    }
    await _startFresh();
  }

  /// "بدء فاتورة جديدة": drops the draft (the screen asks first).
  Future<void> discardAndStartNew() async {
    await _store.clear(user);
    await _startFresh();
  }

  void dismissRestored() => _update((s) => s.copyWith(restored: false));

  /// The customer on the sale; null is "زبون نقدي".
  Future<void> setCustomer(InvoiceCustomerModel? customer) async {
    final s = state;
    if (s is! SaleDraftReady || s.draft.customer == customer) return;
    await _save(s.draft.copyWith(customer: customer));
  }

  /// Marks the lines the server refused, until the draft changes.
  void markRejected(SaleRejectionModel? rejection) =>
      _update((s) => s.copyWith(rejection: rejection));

  /// "تحديث الأسعار بسعر الصرف الجديد" after `rate_changed` (D3): locks
  /// the current rate. The key stays: a refused save was never recorded.
  /// Returns false when the rate could not be fetched.
  Future<bool> refreshRate() async {
    final result = await _rates.current();
    final s = state;
    if (isClosed || s is! SaleDraftReady) return false;
    switch (result) {
      case Success(:final data):
        final draft = s.draft.copyWith(rate: data.rate);
        emit(_ready(draft, rateFromCache: data.cachedAt != null));
        if (_hasContent(draft)) await _store.save(user, draft);
        return true;
      case Failure():
        return false;
    }
  }

  /// The server saved the sale: the draft is done (D5: cleared only now).
  Future<void> finish() => _store.clear(user);

  /// A product the scanner read (catalog id), added like [addProduct].
  /// A product this sale cannot load is skipped.
  Future<void> addScanned(int productId, {int quantity = 1}) async {
    final reader = _products;
    if (reader == null) return;
    final result = await reader.get(ProductId(productId));
    if (isClosed) return;
    if (result case Success(:final data)) {
      await addProduct(data, quantity: quantity);
    }
  }

  /// Adds [quantity] (one by default) of [product], or that many more if
  /// it is already on the sale. Never above the stock; an out-of-stock
  /// product is not added.
  Future<void> addProduct(ProductModel product, {int quantity = 1}) async {
    final s = state;
    if (s is! SaleDraftReady || product.stockQuantity < 1 || quantity < 1) {
      return;
    }
    final lines = s.draft.lines;
    final index = lines.indexWhere((l) => l.productId == product.id);
    if (index >= 0) {
      final line = lines[index];
      // Fresh stock replaces the count seen earlier; the prices stay as
      // first added (the snapshot).
      await _changeLines(
        [...lines]
          ..[index] = line.copyWith(
            stockAvailable: product.stockQuantity,
            quantity: min(line.quantity + quantity, product.stockQuantity),
          ),
      );
      return;
    }
    await _changeLines([
      ...lines,
      SaleDraftLineModel(
        productId: product.id,
        name: product.name,
        unit: product.unit,
        prices: product.prices,
        quantity: min(quantity, product.stockQuantity),
        stockAvailable: product.stockQuantity,
      ),
    ]);
  }

  /// Clamped to 1..stock: the stepper never goes past what is there.
  Future<void> setQuantity(ProductId id, int quantity) => _changeLine(
    id,
    (l) => l.copyWith(quantity: quantity.clamp(1, max(1, l.stockAvailable))),
  );

  /// A price typed for this sale only, in the sale currency. A price equal
  /// to the base price (or null) removes the override.
  Future<void> setPrice(ProductId id, Money? price) async {
    final s = state;
    if (s is! SaleDraftReady) return;
    if (price != null && price.currency != s.draft.currency) {
      throw ArgumentError(
        'Price in ${price.currency.code} on a sale in '
        '${s.draft.currency.code}.',
      );
    }
    await _changeLine(id, (l) {
      final base = _calculator(s.draft)
          .price(l.copyWith(priceOverride: null).toInvoiceLine());
      return l.copyWith(
        priceOverride: price == null || price == base.basePrice ? null : price,
      );
    });
  }

  Future<void> removeLine(ProductId id) async {
    final s = state;
    if (s is! SaleDraftReady) return;
    await _changeLines([
      for (final l in s.draft.lines)
        if (l.productId != id) l,
    ]);
  }

  /// Switches the sale currency. Typed prices are converted at the locked
  /// rate, so an override is never lost.
  Future<void> setCurrency(Currency currency) async {
    final s = state;
    if (s is! SaleDraftReady || s.draft.currency == currency) return;
    final rate = s.draft.rate;
    await _save(
      s.draft.copyWith(
        currency: currency,
        lines: [
          for (final l in s.draft.lines)
            l.copyWith(
              priceOverride: l.priceOverride == null
                  ? null
                  : rate.convert(l.priceOverride!, currency),
            ),
        ],
      ),
    );
  }

  Future<void> setTier(PriceTier tier) async {
    final s = state;
    if (s is! SaleDraftReady || s.draft.tier == tier) return;
    if (tier == PriceTier.wholesale) {
      throw ArgumentError.value(tier, 'tier', 'is not a selling tier');
    }
    await _save(s.draft.copyWith(tier: tier));
  }

  Future<void> _startFresh() async {
    if (state is! SaleDraftStarting) emit(const SaleDraftState.starting());
    final result = await _rates.current();
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        final draft = SaleDraftModel(
          idempotencyKey: newIdempotencyKey(_random),
          currency: Currency.syp,
          tier: PriceTier.retail,
          rate: data.rate,
          startedAt: _clock().toUtc(),
        );
        emit(_ready(draft, rateFromCache: data.cachedAt != null));
      case Failure(:final error):
        emit(SaleDraftState.failure(error));
    }
  }

  Future<void> _changeLine(
    ProductId id,
    SaleDraftLineModel Function(SaleDraftLineModel line) change,
  ) async {
    final s = state;
    if (s is! SaleDraftReady) return;
    await _changeLines([
      for (final l in s.draft.lines)
        if (l.productId == id) change(l) else l,
    ]);
  }

  Future<void> _changeLines(List<SaleDraftLineModel> lines) async {
    final s = state;
    if (s is! SaleDraftReady) return;
    await _save(s.draft.copyWith(lines: List.unmodifiable(lines)));
  }

  /// Prices and shows [draft], then writes it to the device. An empty
  /// draft is removed instead, so there is nothing to restore.
  Future<void> _save(SaleDraftModel draft) async {
    _update(
      (s) =>
          _ready(draft, restored: s.restored, rateFromCache: s.rateFromCache),
    );
    if (_hasContent(draft)) {
      await _store.save(user, draft);
    } else {
      await _store.clear(user);
    }
  }

  void _update(SaleDraftReady Function(SaleDraftReady s) change) {
    final s = state;
    if (s is SaleDraftReady && !isClosed) emit(change(s));
  }

  SaleDraftReady _ready(
    SaleDraftModel draft, {
    bool restored = false,
    bool rateFromCache = false,
  }) => SaleDraftReady(
    draft: draft,
    totals: _calculator(draft)
        .totals([for (final l in draft.lines) l.toInvoiceLine()]),
    restored: restored,
    rateFromCache: rateFromCache,
  );

  InvoiceCalculator _calculator(SaleDraftModel d) => InvoiceCalculator(
    currency: d.currency,
    tier: d.tier,
    rate: d.rate,
    permissions: permissions,
  );

  static bool _hasContent(SaleDraftModel d) =>
      d.lines.isNotEmpty || d.customer != null;
}
