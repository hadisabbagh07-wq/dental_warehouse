import 'dart:math' as math;

import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_scan_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';

/// Plays Laravel's invoices in memory (dev builds and tests), with the
/// same answers and error codes as the collection. A fake may compute, so
/// totals, conversions (at [usdToSyp]) and settlements are worked out here;
/// the app never does this maths.
///
/// Like Laravel, a worker gets `403 forbidden` on price edits, item
/// returns, another worker's invoice or draft and customer accounts. A
/// draft expires [draftLifetime] after it was opened.
/// Stand-in for the cost check: a price below half the list price is
/// `422 below_cost`, and one under the product's lowest price
/// `422 below_min_price`.
final class FakeSalesRepo
    implements
        SaleDraftRepo,
        InvoiceReader,
        ReturnsRepo,
        DebtsRepo,
        DailySalesRepo {
  new({
    required this._user,
    List<ProductModel>? catalog,
    CustomerModel? Function(CustomerId id)? customer,
    DateTime Function()? now,
    this.usdToSyp = fakeUsdToSyp,
    this.latency = const Duration(milliseconds: 300),
    bool seed = true,
  }) : _customer = customer ?? _fakeCustomer,
       _now = now ?? DateTime.now {
    for (final p in catalog ?? fakeCatalog) {
      _products[p.id] = p;
      _stock[p.id] = p.stockQuantity;
    }
    if (seed) _seed();
  }

  /// Who is signed in, as Laravel knows from the token.
  final AppUserModel? Function() _user;
  final CustomerModel? Function(CustomerId id) _customer;
  final DateTime Function() _now;

  /// Whole SYP per USD.
  final int usdToSyp;
  final Duration latency;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  /// When set every call fails with it (a server down, for screens).
  ApiError? failure;

  /// Seller of the seeded invoices that belong to "another worker".
  static const otherSellerId = 99;

  /// The demo worker account of the fake auth repo (user id 1), who has a
  /// seeded history too.
  static const demoSellerId = 1;
  static const demoSellerName = 'سامر الخطيب';
  static const returnWindowDays = 30;
  static const draftLifetime = Duration(minutes: 120);

  final _products = <int, ProductModel>{};
  final _stock = <int, int>{};
  final _invoices = <int, _Invoice>{};
  final _returns = <_Return>[];
  var _nextInvoice = 503;

  /// The next invoice number: given when an invoice is final, so a cancelled
  /// draft leaves no gap (v17).
  var _nextNumber = 503;
  var _nextItem = 5000;
  var _nextReturn = 1;
  var _nextPayment = 1;

  /// The stock the fake server has left for [productId].
  int stockOf(int productId) => _stock[productId] ?? 0;

  static CustomerModel? _fakeCustomer(CustomerId id) =>
      fakeCustomers.where((c) => c.id == id).firstOrNull;

  // ---------------------------------------------------------------- errors

  static const _forbidden = ApiError(
    ApiErrorType.permission,
    statusCode: 403,
    code: ApiCodes.forbidden,
    message: 'هذا الإجراء غير مسموح لصلاحيتك.',
  );

  static const _notFound = ApiError(
    ApiErrorType.notFound,
    statusCode: 404,
    code: ApiCodes.notFound,
    message: 'العنصر المطلوب غير موجود.',
  );

  static const _draftNotFound = ApiError(
    ApiErrorType.notFound,
    statusCode: 404,
    code: ApiCodes.draftNotFound,
    message: 'الفاتورة غير موجودة أو ليست مسودة.',
  );

  static ApiError _invalid(String field, String message, {String? code}) =>
      ApiError(
        ApiErrorType.validation,
        statusCode: 422,
        code: code ?? ApiCodes.validationFailed,
        message: message,
        fieldErrors: {
          field: [message],
        },
      );

  Future<ApiError?> _call() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) return const ApiError(ApiErrorType.network);
    if (failure case final f?) return f;
    if (_user() == null) {
      return const ApiError(
        ApiErrorType.unauthorized,
        statusCode: 401,
        code: ApiCodes.unauthenticated,
      );
    }
    return null;
  }

  /// The reason each draft was cancelled with, for the tests.
  final cancelReasons = <int, String?>{};

  /// How often [finalize] was sent, for tests: a print never sends it.
  int finalizeCalls = 0;

  bool get _isAdmin => _user()?.role != Role.worker;

  /// The invoice, or why the user can't have it.
  ApiResult<_Invoice> _visible(int id, {bool draftRoute = false}) {
    final found = _invoices[id];
    if (found == null) {
      return Failure(draftRoute ? _draftNotFound : _notFound);
    }
    final isDraft = found.status == InvoiceStatus.draft;
    // An expired draft is gone on every route.
    if (isDraft ? _expired(found) : draftRoute) {
      return const Failure(_draftNotFound);
    }
    if (!_isAdmin && found.sellerId != _user()!.id.value) {
      return const Failure(_forbidden);
    }
    return Success(found);
  }

  static DateTime _expiresAt(_Invoice draft) =>
      draft.createdAt.add(draftLifetime);

  bool _expired(_Invoice draft) => !_now().isBefore(_expiresAt(draft));

  Future<ApiResult<InvoiceModel>> _onDraft(
    int id,
    ApiResult<_Invoice> Function(_Invoice draft) change,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    final draft = _visible(id, draftRoute: true);
    if (draft case Failure(:final error)) return Failure(error);
    return switch (change(draft.dataOrNull!)) {
      Success(:final data) => Success(_model(data)),
      Failure(:final error) => Failure(error),
    };
  }

  // ------------------------------------------------------------ the draft

  @override
  Future<ApiResult<InvoiceModel>> open(OpenDraftRequest request) async {
    if (await _call() case final failure?) return Failure(failure);
    CustomerModel? customer;
    if (request.customerId case final id?) {
      customer = _customer(CustomerId(id));
      if (customer == null) {
        return Failure(_invalid('customer_id', 'الزبون غير موجود.'));
      }
    }
    final user = _user()!;
    final draft = _Invoice(
      id: _nextInvoice++,
      sellerId: user.id.value,
      sellerName: user.name,
      customer: customer,
      notes: request.notes,
      createdAt: _now(),
    );
    _invoices[draft.id] = draft;
    return Success(_model(draft));
  }

  @override
  Future<ApiResult<InvoiceModel>> draft(int id) => invoice(id);

  @override
  Future<ApiResult<InvoiceModel?>> openDraft(int sellerId) async {
    if (await _call() case final failure?) return Failure(failure);
    final drafts =
        _invoices.values
            .where(
              (i) =>
                  i.status == InvoiceStatus.draft &&
                  !_expired(i) &&
                  i.sellerId == (_isAdmin ? sellerId : _user()!.id.value),
            )
            .toList()
          ..sort((a, b) => b.id.compareTo(a.id));
    final found =
        drafts.where((d) => d.items.isNotEmpty).firstOrNull ??
        drafts.firstOrNull;
    return Success(found == null ? null : _model(found));
  }

  @override
  Future<ApiResult<InvoiceModel>> addItem(int id, AddItemRequest request) =>
      _onDraft(id, (draft) {
        final barcode = request.barcode?.trim();
        final product = request.productId != null
            ? _products[request.productId]
            : _products.values
                  .where(
                    (p) =>
                        p.barcode == barcode ||
                        p.units.any((u) => u.barcode == barcode),
                  )
                  .firstOrNull;
        if (product == null || !product.isActive) {
          return const Failure(
            ApiError(
              ApiErrorType.notFound,
              statusCode: 404,
              code: ApiCodes.productNotFound,
              message: 'المنتج غير موجود.',
            ),
          );
        }
        if (request.quantity < 1) {
          return Failure(
            _invalid('quantity', 'الكمية يجب أن تكون 1 على الأقل.'),
          );
        }
        final unit = switch (request) {
          AddItemRequest(:final productUnitId?) => product.unit(productUnitId),
          AddItemRequest(productId: null) =>
            product.units.where((u) => u.barcode == barcode).firstOrNull ??
                product.baseUnit,
          _ => product.baseUnit,
        };
        if (request.productUnitId != null && unit == null) {
          return Failure(_unknownUnit);
        }
        final line = draft.items
            .where((i) => i.productId == product.id && i.unit?.id == unit?.id)
            .firstOrNull;
        if (line != null) {
          return _setQuantity(draft, line, line.quantity + request.quantity);
        }
        final pieces = request.quantity * (unit?.factor ?? 1);
        if (stockOf(product.id) < pieces) {
          return Failure(_noStock(product));
        }
        final tier = request.priceTier ?? PriceTier.first;
        if (_lacksPrice(product, unit, tier)) {
          return Failure(_priceMissing(product, tier));
        }
        _stock[product.id] = stockOf(product.id) - pieces;
        draft.items.add(
          _newLine(_nextItem++, product, request.quantity, tier, unit),
        );
        return Success(draft);
      });

  /// Barcodes the fake server is not sure about: it answers a scan of one
  /// with these products to choose from.
  final unsureBarcodes = <String, List<int>>{};

  /// Scans waiting for a choice (true) or already handled (false).
  final _scans = <int, bool>{};

  @override
  Future<ApiResult<SaleScanModel>> scan(int id, String barcode) async {
    if (unsureBarcodes[barcode] case final ids?) {
      return switch (await _onDraft(id, Success.new)) {
        Success(:final data) => () {
          final scan = _scans.length + 1;
          _scans[scan] = true;
          return Success(
            SaleScanModel(
              result: SaleScanResult.needsConfirmation,
              scanId: scan,
              candidates: [for (final p in ids) SaleScanCandidateModel(p)],
              invoice: data,
            ),
          );
        }(),
        Failure(:final error) => Failure(error),
      };
    }
    return switch (await addItem(
      id,
      AddItemRequest.barcode(barcode, quantity: 1),
    )) {
      Success(:final data) => Success(
        SaleScanModel(result: SaleScanResult.autoAdded, invoice: data),
      ),
      Failure(:final error) => Failure(error),
    };
  }

  @override
  Future<ApiResult<InvoiceModel>> confirmScan(
    int id,
    int scanId,
    ConfirmScanRequest request,
  ) async {
    switch (_scans[scanId]) {
      case null:
        return const Failure(_notFound);
      case false:
        return const Failure(
          ApiError(
            ApiErrorType.conflict,
            statusCode: 409,
            code: ApiCodes.scanAlreadyHandled,
            message: 'تمت معالجة هذا المسح مسبقاً.',
          ),
        );
      case true:
        final added = await addItem(
          id,
          AddItemRequest.product(
            request.productId,
            quantity: request.quantity,
            priceTier: request.priceTier,
            productUnitId: request.productUnitId,
          ),
        );
        if (added is Success) _scans[scanId] = false;
        return added;
    }
  }

  /// A new line at the list price of [tier].
  static _Item _newLine(
    int id,
    ProductModel product,
    int quantity,
    PriceTier tier, [
    ProductUnitModel? unit,
  ]) {
    final price = _listPrice(product, unit, tier);
    return _Item(
      id: id,
      productId: product.id,
      productName: product.name,
      unit: unit,
      quantity: quantity,
      tier: tier,
      categoryKey: product.category.mainKey,
      names: product.priceLabels,
      real: price,
      adjusted: price,
    );
  }

  @override
  Future<ApiResult<InvoiceModel>> changeLineTier(
    int id,
    int itemId,
    PriceTier tier, {
    int? productUnitId,
  }) => _onDraft(id, (draft) {
    final line = draft.items.where((i) => i.id == itemId).firstOrNull;
    if (line == null) return const Failure(_notFound);
    final product = _products[line.productId]!;
    if (changedUnits.contains(line.id)) {
      if (productUnitId == null) {
        return Failure(
          _invalid(
            'price_tier',
            'تغيّرت وحدة المنتج «${product.name}» بعد إضافته.',
            code: ApiCodes.unitChanged,
          ),
        );
      }
      changedUnits.remove(line.id);
    }
    if (_lacksPrice(product, line.unit, tier)) {
      return Failure(_priceMissing(product, tier));
    }
    // Switching drops a hand-edited price: the line takes the new list
    // price.
    line
      ..tier = tier
      ..real = _listPrice(product, line.unit, tier)
      ..adjusted = line.real;
    return Success(draft);
  });

  /// Lines whose unit was edited in the dashboard since they were added.
  final changedUnits = <int>{};

  @override
  Future<ApiResult<InvoiceModel>> changeLineUnit(
    int id,
    int itemId,
    int productUnitId,
  ) async {
    if (_invoices[id] case final invoice?
        when invoice.status != InvoiceStatus.draft) {
      return Failure(
        _invalid(
          'product_unit_id',
          'لا يمكن تغيير الوحدة إلا في مسودة.',
          code: ApiCodes.unitDraftOnly,
        ),
      );
    }
    return await _onDraft(id, (draft) {
      final line = draft.items.where((i) => i.id == itemId).firstOrNull;
      if (line == null) return const Failure(_notFound);
      final product = _products[line.productId]!;
      final unit = product.unit(productUnitId);
      if (unit == null) return Failure(_unknownUnit);
      if (draft.items.any(
        (i) => i != line && i.productId == product.id && i.unit?.id == unit.id,
      )) {
        return Failure(
          _invalid(
            'product_unit_id',
            'المنتج «${product.name}» موجود في الفاتورة بوحدة '
                '«${unit.name}». عدّل كمية ذلك السطر.',
            code: ApiCodes.unitAlreadyInInvoice,
          ),
        );
      }
      final extra = line.quantity * (unit.factor - line.factor);
      if (extra > stockOf(product.id)) return Failure(_noStock(product));
      if (_lacksPrice(product, unit, line.tier)) {
        return Failure(_priceMissing(product, line.tier));
      }
      _stock[product.id] = stockOf(product.id) - extra;
      changedUnits.remove(line.id);
      line
        ..unit = unit
        ..real = _listPrice(product, unit, line.tier)
        ..adjusted = line.real;
      return Success(draft);
    });
  }

  static final ApiError _unknownUnit = _invalid(
    'product_unit_id',
    'الوحدة المختارة غير موجودة لهذا المنتج.',
  );

  static MoneyPair _listPrice(
    ProductModel product,
    ProductUnitModel? unit,
    PriceTier tier,
  ) => (unit?.prices ?? product.prices).of(tier);

  static bool _lacksPrice(
    ProductModel product,
    ProductUnitModel? unit,
    PriceTier tier,
  ) => (unit?.missingPrices ?? product.missingPrices).contains(tier);

  static ApiError _priceMissing(ProductModel product, PriceTier tier) =>
      _invalid(
        'price_tier',
        'المنتج «${product.name}» بلا سعر محدد هنا. '
            'يحدده المدير العام من لوحة التحكم.',
        code: ApiCodes.priceMissing,
      );

  ApiError _noStock(ProductModel product) => _invalid(
    'quantity',
    'الكمية المتوفرة من «${product.name}» هي ${stockOf(product.id)} فقط.',
    code: ApiCodes.insufficientStock,
  );

  ApiResult<_Invoice> _setQuantity(_Invoice draft, _Item line, int quantity) {
    if (quantity < 1) {
      return Failure(_invalid('quantity', 'الكمية يجب أن تكون 1 على الأقل.'));
    }
    final extra = (quantity - line.quantity) * line.factor;
    if (extra > stockOf(line.productId)) {
      return Failure(_noStock(_products[line.productId]!));
    }
    _stock[line.productId] = stockOf(line.productId) - extra;
    line.quantity = quantity;
    return Success(draft);
  }

  @override
  Future<ApiResult<InvoiceModel>> changeQuantity(
    int id,
    int itemId,
    int quantity,
  ) => _onDraft(id, (draft) {
    final line = draft.items.where((i) => i.id == itemId).firstOrNull;
    if (line == null) return const Failure(_notFound);
    return _setQuantity(draft, line, quantity);
  });

  @override
  Future<ApiResult<InvoiceModel>> removeItem(int id, int itemId) =>
      _onDraft(id, (draft) {
        final line = draft.items.where((i) => i.id == itemId).firstOrNull;
        if (line == null) return const Failure(_notFound);
        _stock[line.productId] = stockOf(line.productId) + line.pieces;
        draft.items.remove(line);
        return Success(draft);
      });

  @override
  Future<ApiResult<InvoiceModel>> update(int id, UpdateDraftRequest request) =>
      _onDraft(id, (draft) {
        if (request.customerId case final customerId?) {
          final customer = _customer(CustomerId(customerId));
          if (customer == null) {
            return Failure(_invalid('customer_id', 'الزبون غير موجود.'));
          }
          draft.customer = customer;
        }
        if (request.notes case final notes?) draft.notes = notes;
        return Success(draft);
      });

  @override
  Future<ApiResult<InvoiceModel>> editPrices(
    int id,
    EditPricesRequest request,
  ) => _onDraft(id, (draft) {
    if (!_isAdmin) return const Failure(_forbidden);
    final currency = _currency(request.currency);
    final changes = <_Item, MoneyPair>{};
    for (final edit in request.items) {
      final line = draft.items.where((i) => i.id == edit.id).firstOrNull;
      if (line == null) return const Failure(_notFound);
      final price = _pairFrom(edit.adjustedUnitPrice.units, currency);
      if (price.usd.units * 2 < line.real.usd.units) {
        return Failure(
          _invalid('items', 'السعر أقل من التكلفة.', code: ApiCodes.belowCost),
        );
      }
      final product = _products[line.productId];
      final min = (line.unit?.minPrices ?? product?.minPrices)?.of(line.tier);
      if (product != null &&
          min != null &&
          edit.adjustedUnitPrice.isLessThan(min.inCurrency(currency))) {
        return Failure(
          _invalid(
            'items',
            'أقل سعر مسموح للمنتج «${product.name}» هو '
                '${min.usd.toDecimalString()}\$ '
                '(${min.syp.toDecimalString()} ل.س).',
            code: ApiCodes.belowMinPrice,
          ),
        );
      }
      changes[line] = price;
    }
    changes.forEach((line, price) => line.adjusted = price);
    return Success(draft);
  });

  @override
  Future<ApiResult<InvoiceModel>> finalize(int id, FinalizeRequest request) {
    finalizeCalls++;
    return _onDraft(id, (draft) {
      if (draft.items.isEmpty) {
        return Failure(
          _invalid(
            'items',
            'أضف منتجاً واحداً على الأقل.',
            code: ApiCodes.invoiceEmpty,
          ),
        );
      }
      if (request.paymentMode != PaymentMode.full && draft.customer == null) {
        return Failure(
          _invalid(
            'customer_id',
            'البيع بالدين يحتاج زبوناً.',
            code: ApiCodes.customerRequired,
          ),
        );
      }
      final paid = switch (request.paymentMode) {
        PaymentMode.full => draft.adjustedTotal,
        PaymentMode.debt => _zero,
      };
      draft
        ..status = InvoiceStatus.finalized
        ..sequence = _nextNumber++
        ..finalizedAt = _now()
        ..dueDate = request.dueDate
        ..paid = paid;
      if (!paid.usd.isZero) {
        draft.payments.add(
          _PaymentEntry(
            id: _nextPayment++,
            amount: paid,
            currency: request.paymentCurrency,
            method: request.paymentMethod,
            paidAt: _now(),
          ),
        );
      }
      return Success(draft);
    });
  }

  @override
  Future<ApiResult<InvoiceModel>> cancel(int id, {String? reason}) =>
      _onDraft(id, (draft) {
        cancelReasons[id] = reason;
        for (final line in draft.items) {
          _stock[line.productId] = stockOf(line.productId) + line.pieces;
        }
        draft.status = InvoiceStatus.cancelled;
        return Success(draft);
      });

  // --------------------------------------------------------------- reading

  @override
  Future<ApiResult<PageData<InvoiceModel>>> invoices(
    InvoicesQueryRequest query,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    bool has(String? text, String? wanted) =>
        wanted == null ||
        wanted.trim().isEmpty ||
        (text ?? '').toLowerCase().contains(wanted.trim().toLowerCase());
    bool onOrAfter(DateTime at, DateTime? from) =>
        from == null || !_day(at).isBefore(_day(from));
    bool onOrBefore(DateTime at, DateTime? to) =>
        to == null || !_day(at).isAfter(_day(to));
    final matches =
        _invoices.values
            .where(
              (i) =>
                  // Drafts: everyone sees only their own, an admin too (v17).
                  (i.sellerId == _user()!.id.value ||
                      _isAdmin && query.status != InvoiceStatus.draft) &&
                  (query.status == null || i.status == query.status) &&
                  // Only final invoices are invoices; a draft is listed when
                  // drafts are asked for.
                  (i.finalizedAt != null ||
                      query.status == InvoiceStatus.draft) &&
                  (query.paymentStatus == null ||
                      query.paymentStatus!
                          .split(',')
                          .contains(i.paymentStatus.name)) &&
                  !(i.status == InvoiceStatus.draft && _expired(i)) &&
                  (!_isAdmin ||
                      query.status == InvoiceStatus.draft ||
                      query.sellerId == null ||
                      i.sellerId == query.sellerId) &&
                  (has(i.customer?.name, query.customerName) ||
                      has(i.customer?.shopName, query.customerName)) &&
                  (has(i.customer?.name, query.search) ||
                      has(i.customer?.shopName, query.search) ||
                      has(i.number, query.search)) &&
                  onOrAfter(i.createdAt, query.dateFrom) &&
                  onOrBefore(i.createdAt, query.dateTo),
            )
            .toList()
          ..sort((a, b) {
            final byDate = b.createdAt.compareTo(a.createdAt);
            return byDate != 0 ? byDate : b.id.compareTo(a.id);
          });
    final perPage = math.max(1, query.perPage);
    final lastPage = math.max(1, (matches.length / perPage).ceil());
    final page = query.page.clamp(1, lastPage);
    return Success(
      PageData(
        items: [
          for (final i in matches.skip((page - 1) * perPage).take(perPage))
            _model(i, withLines: false),
        ],
        pagination: Pagination(
          currentPage: page,
          lastPage: lastPage,
          perPage: perPage,
          total: matches.length,
        ),
      ),
    );
  }

  static DateTime _day(DateTime at) => DateTime.utc(at.year, at.month, at.day);

  @override
  Future<ApiResult<InvoiceModel>> invoice(int id) async {
    if (await _call() case final failure?) return Failure(failure);
    return switch (_visible(id)) {
      Success(:final data) => Success(_model(data)),
      Failure(:final error) => Failure(error),
    };
  }

  @override
  Future<ApiResult<InvoiceModel>> byNumber(String invoiceNumber) async {
    if (await _call() case final failure?) return Failure(failure);
    final wanted = invoiceNumber.trim().toUpperCase();
    final found = _invoices.values
        .where((i) => i.finalizedAt != null && i.number == wanted)
        .firstOrNull;
    if (found == null) return const Failure(_notFound);
    return switch (_visible(found.id)) {
      Success(:final data) => Success(_model(data)),
      Failure(:final error) => Failure(error),
    };
  }

  // --------------------------------------------------------------- returns

  @override
  Future<ApiResult<ReturnTapModel>> returnItem(
    int invoiceId,
    int itemId, {
    int? quantity,
  }) async {
    if (await _call() case final failure?) return Failure(failure);
    final visible = _visible(invoiceId);
    if (visible case Failure(:final error)) return Failure(error);
    final invoice = visible.dataOrNull!;
    if (!_isAdmin) return const Failure(_forbidden);
    if (invoice.status != InvoiceStatus.finalized) {
      return Failure(_invalid('invoice', 'لا يمكن الإرجاع من هذه الفاتورة.'));
    }
    if (!_windowOpen(invoice)) {
      return Failure(
        _invalid(
          'invoice',
          'انتهت مدة الإرجاع ($returnWindowDays يوماً).',
          code: ApiCodes.returnWindowClosed,
        ),
      );
    }
    final line = invoice.items.where((i) => i.id == itemId).firstOrNull;
    if (line == null) return const Failure(_notFound);
    final count = quantity ?? line.returnable;
    if (count < 1 || count > line.returnable) {
      return Failure(
        _invalid(
          'quantity',
          'الكمية القابلة للإرجاع ${line.returnable}.',
          code: ApiCodes.returnQuantityExceeded,
        ),
      );
    }
    final open = _returns
        .where((r) => r.invoiceId == invoice.id && r.deferred)
        .firstOrNull;
    final ret =
        open ??
        (_Return(
          id: _nextReturn++,
          invoiceId: invoice.id,
          invoiceNumber: invoice.number,
          customer: invoice.customer,
          processedBy: (id: _user()!.id.value, name: _user()!.name),
          returnedAt: _now(),
        )..also(_returns.add));
    ret.items.add((line: line, quantity: count));
    line.returned += count;
    _stock[line.productId] = stockOf(line.productId) + count * line.factor;
    return Success(
      ReturnTapModel(returned: _returnModel(ret), invoice: _model(invoice)),
    );
  }

  bool _windowOpen(_Invoice invoice) {
    final deadline = _deadline(invoice);
    return deadline != null && !_now().isAfter(deadline);
  }

  static DateTime? _deadline(_Invoice invoice) => switch (invoice.finalizedAt) {
    final at? => DateTime.utc(
      at.year,
      at.month,
      at.day + returnWindowDays,
      23,
      59,
      59,
    ),
    null => null,
  };

  @override
  Future<ApiResult<InvoiceModel>> reissue(
    int invoiceId,
    ReissueRequest request,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    final visible = _visible(invoiceId);
    if (visible case Failure(:final error)) return Failure(error);
    final old = visible.dataOrNull!;
    final ret = _returns
        .where((r) => r.invoiceId == old.id && r.deferred)
        .firstOrNull;
    if (old.status != InvoiceStatus.finalized || ret == null) {
      return Failure(
        _invalid(
          'invoice',
          'هذه الفاتورة استُبدلت أو لا يوجد ما يُرجع منها.',
          code: old.status == InvoiceStatus.replaced
              ? ApiCodes.invoiceReplaced
              : null,
        ),
      );
    }
    if (request.settlement == ReturnSettlement.refund &&
        request.refundCurrency == null) {
      return Failure(_invalid('refund_currency', 'اختر عملة الإرجاع.'));
    }
    final returned = ret.total;
    final oldDue = old.due;
    final debtReduced = _min(returned, oldDue);
    final rest = _minus(returned, debtReduced);
    ret
      ..deferred = false
      ..debtReduced = debtReduced
      ..reason = request.reason;
    if (request.settlement == ReturnSettlement.refund) {
      ret.refund = (
        pair: rest,
        currency: request.refundCurrency!,
        method: request.refundMethod ?? PaymentMethod.cash,
      );
    } else {
      ret.storeCredit = rest;
    }
    final fresh = _Invoice(
      id: _nextInvoice++,
      sellerId: old.sellerId,
      sellerName: old.sellerName,
      customer: old.customer,
      notes: old.notes,
      createdAt: _now(),
    );
    for (final line in old.items) {
      final left = line.quantity - line.returned;
      if (left > 0) {
        fresh.items.add(
          _Item(
            id: _nextItem++,
            productId: line.productId,
            productName: line.productName,
            unit: line.unit,
            quantity: left,
            tier: line.tier,
            categoryKey: line.categoryKey,
            names: line.names,
            real: line.real,
            adjusted: line.adjusted,
          ),
        );
      }
    }
    final newDue = _minus(oldDue, debtReduced);
    fresh
      ..status = InvoiceStatus.finalized
      ..sequence = _nextNumber++
      ..finalizedAt = old.finalizedAt
      ..dueDate = old.dueDate
      ..paid = _minus(fresh.adjustedTotal, newDue)
      ..reason = ReissueReason.returned
      ..replaces = old;
    old
      ..status = InvoiceStatus.replaced
      ..replacedBy = fresh;
    ret.reissuedInvoiceId = fresh.id;
    _invoices[fresh.id] = fresh;
    return Success(_model(fresh));
  }

  @override
  Future<ApiResult<List<ReturnModel>>> returnsOf(int invoiceId) async {
    if (await _call() case final failure?) return Failure(failure);
    if (_visible(invoiceId) case Failure(:final error)) return Failure(error);
    return Success([
      for (final r in _returns)
        if (r.invoiceId == invoiceId) _returnModel(r),
    ]);
  }

  // ----------------------------------------------------------------- debts

  @override
  Future<ApiResult<PaymentModel>> pay(
    int invoiceId,
    PayInvoiceRequest request,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    if (!_isAdmin) return const Failure(_forbidden);
    final visible = _visible(invoiceId);
    if (visible case Failure(:final error)) return Failure(error);
    final invoice = visible.dataOrNull!;
    if (invoice.status != InvoiceStatus.finalized) {
      return Failure(_invalid('invoice', 'لا يمكن الدفع على هذه الفاتورة.'));
    }
    final currency = _currency(request.currency);
    final due = invoice.due;
    if (request.amount.units <= 0) {
      return Failure(_invalid('amount', 'أدخل المبلغ.'));
    }
    if (request.amount.units > _side(due, currency)) {
      return Failure(
        _invalid(
          'amount',
          'المبلغ أكبر من المتبقي على الفاتورة.',
          code: ApiCodes.amountExceedsDue,
        ),
      );
    }
    // Paying the whole rest in one currency clears both sides.
    final value = request.amount.units == _side(due, currency)
        ? due
        : _pairFrom(request.amount.units, currency);
    invoice.paid = _plus(invoice.paid, value);
    final entry = _PaymentEntry(
      id: _nextPayment++,
      amount: value,
      currency: request.currency,
      method: request.method,
      paidAt: _now(),
    );
    invoice.payments.add(entry);
    return Success(
      PaymentModel(
        id: entry.id,
        currency: request.currency,
        amount: request.amount,
        value: value,
        exchangeRate: _rate,
        method: request.method,
        paidAt: entry.paidAt,
        allocations: [
          PaymentAllocationModel(
            invoiceId: invoice.id,
            invoiceNumber: invoice.number,
            amountUsd: value.usd,
          ),
        ],
      ),
    );
  }

  @override
  Future<ApiResult<InvoiceModel>> changePaymentStatus(
    int invoiceId,
    PaymentStatusRequest request,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    if (!_isAdmin) return const Failure(_forbidden);
    final visible = _visible(invoiceId);
    if (visible case Failure(:final error)) return Failure(error);
    final invoice = visible.dataOrNull!;
    if (invoice.status != InvoiceStatus.finalized) {
      return Failure(
        _invalid('invoice', 'لا يمكن تغيير حالة الدفع لهذه الفاتورة.'),
      );
    }
    switch (request.paymentStatus) {
      case PaymentStatusChange.paid:
        if (invoice.due.usd.units <= 0) {
          return Failure(
            _invalid(
              'payment_status',
              'الفاتورة مدفوعة بالكامل أصلاً.',
              code: ApiCodes.alreadyPaid,
            ),
          );
        }
        // One payment for everything still due.
        invoice.payments.add(
          _PaymentEntry(
            id: _nextPayment++,
            amount: invoice.due,
            currency: request.currency!,
            method: request.method ?? PaymentMethod.cash,
            paidAt: _now(),
          ),
        );
        invoice.paid = invoice.adjustedTotal;
      case PaymentStatusChange.unpaid:
        if (invoice.paid.usd.isZero) {
          return Failure(
            _invalid('payment_status', 'الفاتورة غير مدفوعة أصلاً.'),
          );
        }
        // Target (backend follow-up): nobody can be asked to pay a
        // walk-in debt.
        if (invoice.customer == null) {
          return Failure(
            _invalid(
              'payment_status',
              'لا يمكن تحويل فاتورة بلا زبون إلى دين.',
              code: ApiCodes.customerRequired,
            ),
          );
        }
        // Voids this invoice's payments: a full debt again.
        for (final p in invoice.payments) {
          p.isVoided = true;
        }
        invoice.paid = _zero;
    }
    return Success(_model(invoice));
  }

  @override
  Future<ApiResult<CustomerAccountModel>> account(CustomerId customer) async {
    if (await _call() case final failure?) return Failure(failure);
    if (!_isAdmin) return const Failure(_forbidden);
    final found = _customer(customer);
    if (found == null) return const Failure(_notFound);
    final finals = [
      for (final i in _invoices.values)
        if (i.customer?.id == customer && i.status == InvoiceStatus.finalized)
          i,
    ];
    var invoiced = _zero;
    var paid = _zero;
    var due = _zero;
    for (final i in finals) {
      invoiced = _plus(invoiced, i.adjustedTotal);
      paid = _plus(paid, i.paid);
      due = _plus(due, i.due);
    }
    var overdue = _zero;
    for (final i in finals) {
      if (_overdue(i)) overdue = _plus(overdue, i.due);
    }
    var credit = _zero;
    for (final r in _returns) {
      if (r.customer?.id == customer) credit = _plus(credit, r.storeCredit);
    }
    final open = [
      for (final i in finals)
        if (!i.due.usd.isZero) i,
    ];
    return Success(
      CustomerAccountModel(
        customer: found,
        invoiced: invoiced,
        paid: paid,
        outstandingDebt: due,
        overdueDebt: overdue,
        credit: credit,
        netBalance: _minus(due, credit),
        openInvoicesCount: open.length,
        openInvoices: [
          for (final i in open)
            OpenInvoiceModel(
              id: i.id,
              invoiceNumber: i.number,
              finalizedAt: i.finalizedAt,
              dueDate: i.dueDate,
              isOverdue: _overdue(i),
              paymentStatus: i.paymentStatus,
              total: i.adjustedTotal,
              paid: i.paid,
              due: i.due,
            ),
        ],
      ),
    );
  }

  /// A final invoice with something left, past its due date.
  bool _overdue(_Invoice i) =>
      i.status == InvoiceStatus.finalized &&
      i.dueDate != null &&
      !i.due.usd.isZero &&
      _now().isAfter(i.dueDate!);

  // ---------------------------------------------------- fake money maths

  MoneyValue get _rate => MoneyValue(usdToSyp * MoneyValue.scale, Currency.syp);

  static const _zero = MoneyPair(
    usd: MoneyValue(0, Currency.usd),
    syp: MoneyValue(0, Currency.syp),
  );

  static Currency _currency(MoneyCurrency c) => switch (c) {
    MoneyCurrency.usd => Currency.usd,
    MoneyCurrency.syp => Currency.syp,
  };

  static int _side(MoneyPair pair, Currency currency) =>
      pair.inCurrency(currency).units;

  /// [units] of [currency] as a pair: SYP to the nearest 10, USD to 4
  /// decimals.
  MoneyPair _pairFrom(int units, Currency currency) => switch (currency) {
    Currency.usd => _pair(units, fakeSypUnits(units, rate: usdToSyp)),
    Currency.syp => _pair((units / usdToSyp).round(), units),
  };

  static MoneyPair _pair(int usd, int syp) => MoneyPair(
    usd: MoneyValue(usd, Currency.usd),
    syp: MoneyValue(syp, Currency.syp),
  );

  static MoneyPair _plus(MoneyPair a, MoneyPair b) =>
      _pair(a.usd.units + b.usd.units, a.syp.units + b.syp.units);

  static MoneyPair _minus(MoneyPair a, MoneyPair b) =>
      _pair(a.usd.units - b.usd.units, a.syp.units - b.syp.units);

  static MoneyPair _times(MoneyPair a, int n) =>
      _pair(a.usd.units * n, a.syp.units * n);

  static MoneyPair _min(MoneyPair a, MoneyPair b) =>
      a.usd.units <= b.usd.units ? a : b;

  // ------------------------------------------------------------ to models

  static const Map<InvoiceStatus, String> _statusLabels = {
    InvoiceStatus.draft: 'مسودة',
    InvoiceStatus.finalized: 'نهائية',
    InvoiceStatus.cancelled: 'ملغاة',
    InvoiceStatus.replaced: 'مستبدلة',
  };

  static String _money(MoneyValue v) => v.toDecimalString();

  InvoiceModel _model(_Invoice i, {bool withLines = true}) {
    final adjusted = i.adjustedTotal;
    final due = i.due;
    return InvoiceModel(
      id: i.id,
      invoiceNumber: i.number,
      status: i.status,
      statusLabel: _statusLabels[i.status],
      exchangeRate: _rate,
      customer: i.customer,
      seller: PersonRefModel(id: i.sellerId, name: i.sellerName),
      // Admins and workers get no list prices (`real`).
      totals: InvoiceTotalsModel(adjusted: adjusted),
      payment: InvoicePaymentInfoModel(
        status: i.paymentStatus,
        paid: i.paid,
        due: due,
        summary:
            'دفع ${_money(i.paid.usd)} من ${_money(adjusted.usd)} \$ '
            '(${_money(i.paid.syp)} من ${_money(adjusted.syp)} ل.س)',
        dueDate: i.dueDate,
        isOverdue: _overdue(i),
      ),
      returns: InvoiceReturnsInfoModel(
        windowDays: returnWindowDays,
        deadline: _deadline(i),
        isWindowOpen: i.status == InvoiceStatus.finalized && _windowOpen(i),
        returned: [
          for (final r in _returns)
            if (r.invoiceId == i.id) r.total,
        ].fold(_zero, _plus),
      ),
      reissue: InvoiceReissueModel(
        reason: i.reason,
        reasonLabel: switch (i.reason) {
          ReissueReason.returned => 'إرجاع',
          ReissueReason.settlement => 'تسوية',
          _ => null,
        },
        replaces: i.replaces?.ref,
        replacedBy: i.replacedBy?.ref,
      ),
      notes: i.notes,
      items: withLines
          ? [
              for (final line in i.items)
                InvoiceItemModel(
                  id: line.id,
                  productId: line.productId,
                  productName: line.productName,
                  quantity: line.quantity,
                  priceTier: line.tier,
                  productUnitId: line.unit?.id,
                  unitName: line.unit?.name,
                  unitFactor: line.factor,
                  baseQuantity: line.pieces,
                  singleUnit: _products[line.productId]?.units.length == 1,
                  categoryKey: line.categoryKey,
                  productPriceNames: line.names,
                  missingPrices:
                      line.unit?.missingPrices ??
                      _products[line.productId]?.missingPrices ??
                      const {},
                  returnedQuantity: line.returned,
                  returnableQuantity: i.status == InvoiceStatus.finalized
                      ? line.returnable
                      : 0,
                  adjustedUnitPrice: line.adjusted,
                  adjustedLineTotal: _times(line.adjusted, line.quantity),
                ),
            ]
          : const [],
      payments: withLines
          ? [
              for (final p in i.payments)
                InvoicePaymentEntryModel(
                  paymentId: p.id,
                  amount: p.amount,
                  currency: p.currency,
                  method: p.method,
                  paidAt: p.paidAt,
                  isVoided: p.isVoided,
                ),
            ]
          : const [],
      paymentStatus: i.paymentStatus,
      expiresAt: i.status == InvoiceStatus.draft ? _expiresAt(i) : null,
      finalizedAt: i.finalizedAt,
      createdAt: i.createdAt,
    );
  }

  ReturnModel _returnModel(_Return r) => ReturnModel(
    id: r.id,
    returnNumber: 'RET-202612-${r.id.toString().padLeft(5, '0')}',
    invoice: InvoiceRefModel(id: r.invoiceId, invoiceNumber: r.invoiceNumber),
    customer: switch (r.customer) {
      final c? => PersonRefModel(id: c.id.value, name: c.name),
      null => null,
    },
    processedBy: PersonRefModel(id: r.processedBy.id, name: r.processedBy.name),
    total: r.total,
    settlement: ReturnSettlementModel(
      debtReduced: r.debtReduced,
      storeCredit: r.storeCredit,
      refund: switch (r.refund) {
        (:final pair, :final currency, :final method) => RefundModel(
          usd: pair.usd,
          currency: currency,
          amount: pair.inCurrency(_currency(currency)),
          method: method,
        ),
        null => const RefundModel(usd: MoneyValue(0, Currency.usd)),
      },
    ),
    deferred: r.deferred,
    reissuedInvoiceId: r.reissuedInvoiceId,
    reason: r.reason,
    returnedAt: r.returnedAt,
    items: [
      for (final (:line, :quantity) in r.items)
        ReturnItemModel(
          invoiceItemId: line.id,
          productId: line.productId,
          productName: line.productName,
          unitName: line.unit?.name,
          quantity: quantity,
          unitPrice: line.adjusted,
          lineTotal: _times(line.adjusted, quantity),
        ),
    ],
  );

  // ---------------------------------------------------------- daily sales

  /// Final invoices of the UTC day, like the server today
  /// (docs/api_contract.md follow-up 2), best seller first.
  @override
  Future<ApiResult<DailySalesModel>> today() async {
    if (await _call() case final failure?) return Failure(failure);
    final now = _now().toUtc();
    final day = DateTime(now.year, now.month, now.day);
    bool isToday(DateTime? at) {
      final utc = at?.toUtc();
      return utc != null && DateTime(utc.year, utc.month, utc.day) == day;
    }

    final bySeller = <int, List<_Invoice>>{};
    for (final i in _invoices.values) {
      if (i.status == InvoiceStatus.finalized &&
          isToday(i.finalizedAt) &&
          (_isAdmin || i.sellerId == _user()!.id.value)) {
        (bySeller[i.sellerId] ??= []).add(i);
      }
    }
    int units(Iterable<_Invoice> all) =>
        all.expand((i) => i.items).fold(0, (sum, l) => sum + l.pieces);
    MoneyPair revenue(Iterable<_Invoice> all) =>
        all.map((i) => i.adjustedTotal).fold(_zero, _plus);
    final everything = bySeller.values.expand((i) => i);
    return Success(
      DailySalesModel(
        date: day,
        scope: _isAdmin ? SalesScope.all : SalesScope.own,
        total: SalesTotalModel(
          invoicesCount: everything.length,
          unitsSold: units(everything),
          revenue: revenue(everything),
        ),
        sellers: [
          for (final MapEntry(key: id, value: sales) in bySeller.entries)
            SellerSalesModel(
              sellerId: id,
              sellerName: sales.first.sellerName,
              invoicesCount: sales.length,
              unitsSold: units(sales),
              revenue: revenue(sales),
            ),
        ]..sort((a, b) => b.revenue.usd.units.compareTo(a.revenue.usd.units)),
      ),
    );
  }

  // ----------------------------------------------------------------- seed

  /// Three final invoices of [otherSellerId] ("another worker"): one paid,
  /// one partly paid, one on debt, for the admin list and the 403s. Then
  /// the demo worker's history: paid today, a debt and a partial sale with
  /// due dates, a cancelled draft, and a sale replaced by a new invoice
  /// after a return. Like Laravel, numbers grow with the date: the seed
  /// uses 494-502 and new sales start at 503.
  void _seed() {
    final customers = [
      for (final id in const [2, 4, 9]) ?_customer(CustomerId(id)),
    ];
    final products = _products.values.where((p) => p.isActive).take(3).toList();
    if (customers.isEmpty || products.isEmpty) return;
    for (var n = 0; n < 3; n++) {
      final customer = customers[n % customers.length];
      final product = products[n % products.length];
      final at = _now().subtract(Duration(days: 3 - n));
      final line = _newLine(_nextItem++, product, 2, PriceTier.first);
      final price = line.real;
      final invoice = _Invoice(
        id: const [497, 499, 501][n],
        sellerId: otherSellerId,
        sellerName: 'لين (وركر)',
        customer: customer,
        createdAt: at,
      )..items.add(line);
      invoice
        ..status = InvoiceStatus.finalized
        ..sequence = invoice.id
        ..finalizedAt = at
        ..paid = switch (n) {
          0 => invoice.adjustedTotal,
          1 => _pairFrom(price.syp.units, Currency.syp),
          _ => _zero,
        };
      _invoices[invoice.id] = invoice;
    }
    _seedDemoWorker(customers, products);
  }

  void _seedDemoWorker(
    List<CustomerModel> customers,
    List<ProductModel> products,
  ) {
    var itemId = 4000;
    _Invoice sale(
      int id, {
      required Duration ago,
      required int product,
      required int quantity,
      CustomerModel? customer,
      Duration? dueIn,
    }) {
      final p = products[product % products.length];
      final at = _now().subtract(ago);
      final invoice =
          _Invoice(
              id: id,
              sellerId: demoSellerId,
              sellerName: demoSellerName,
              customer: customer,
              createdAt: at,
            )
            ..items.add(_newLine(itemId++, p, quantity, PriceTier.first))
            ..status = InvoiceStatus.finalized
            ..sequence = id
            ..finalizedAt = at
            ..dueDate = dueIn == null ? null : _now().add(dueIn);
      return _invoices[id] = invoice;
    }

    CustomerModel? customer(int id) =>
        customers.where((c) => c.id == CustomerId(id)).firstOrNull;

    final old = sale(
      494,
      ago: const Duration(days: 8, hours: 2),
      product: 0,
      quantity: 3,
      customer: customer(2),
    );
    old.paid = old.adjustedTotal;
    final reissued = sale(
      495,
      ago: const Duration(days: 8),
      product: 0,
      quantity: 2,
      customer: customer(2),
    );
    reissued
      ..paid = reissued.adjustedTotal
      ..reason = ReissueReason.returned
      ..replaces = old
      ..notes = 'بدل الفاتورة ${old.number} (مرتجع)';
    old
      ..status = InvoiceStatus.replaced
      ..reason = ReissueReason.returned
      ..replacedBy = reissued;
    // One of the three came back; it was paid, so it became store credit.
    final line = old.items.single..returned = 1;
    _returns.add(
      _Return(
          id: _nextReturn++,
          invoiceId: old.id,
          invoiceNumber: old.number,
          customer: old.customer,
          processedBy: (id: 2, name: 'رامي الحلبي'),
          returnedAt: _now().subtract(const Duration(days: 8)),
        )
        ..items.add((line: line, quantity: 1))
        ..deferred = false
        ..storeCredit = line.adjusted
        ..reissuedInvoiceId = reissued.id,
    );
    sale(
      496,
      ago: const Duration(days: 4),
      product: 1,
      quantity: 1,
      customer: customer(4),
    ).status = InvoiceStatus.cancelled;
    final partial = sale(
      498,
      ago: const Duration(days: 2, hours: 3),
      product: 1,
      quantity: 4,
      customer: customer(9),
      dueIn: const Duration(days: 10),
    );
    partial.paid = _times(partial.items.single.adjusted, 1);
    // A debt already past its due date.
    sale(
      500,
      ago: const Duration(days: 1, hours: 1),
      product: 2,
      quantity: 2,
      customer: customer(2),
      dueIn: const Duration(hours: -12),
    );
    final today = sale(
      502,
      ago: const Duration(hours: 1),
      product: 2,
      quantity: 1,
    );
    today.paid = today.adjustedTotal;
  }
}

final class _Item {
  new({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.tier,
    required this.real,
    required this.adjusted,
    this.categoryKey,
    this.names,
    this.unit,
  });

  final int id;
  final int productId;
  final String productName;
  final String? categoryKey;
  final PriceNames? names;

  /// Null: a product without units.
  ProductUnitModel? unit;
  int quantity;
  PriceTier tier;

  int returned = 0;
  MoneyPair real;
  MoneyPair adjusted;

  int get returnable => quantity - returned;

  /// Base units in one of this line's unit, and in the whole line.
  int get factor => unit?.factor ?? 1;
  int get pieces => quantity * factor;
}

final class _PaymentEntry {
  new({
    required this.id,
    required this.amount,
    required this.currency,
    required this.method,
    required this.paidAt,
  });

  final int id;
  final MoneyPair amount;
  final MoneyCurrency currency;
  final PaymentMethod method;
  final DateTime paidAt;
  bool isVoided = false;
}

final class _Invoice {
  new({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.createdAt,
    this.customer,
    this.notes,
  });

  final int id;
  final int sellerId;
  final String sellerName;
  final DateTime createdAt;
  CustomerModel? customer;
  String? notes;
  InvoiceStatus status = InvoiceStatus.draft;

  DateTime? finalizedAt;
  DateTime? dueDate;
  MoneyPair paid = FakeSalesRepo._zero;
  ReissueReason? reason;
  _Invoice? replaces;
  _Invoice? replacedBy;
  final items = <_Item>[];
  final payments = <_PaymentEntry>[];

  /// Null until it is final.
  int? sequence;

  /// A draft has only a temporary name (v17).
  String get number => switch (sequence) {
    null => 'DRAFT-$id',
    final n => 'INV-202612-${n.toString().padLeft(5, '0')}',
  };

  InvoiceRefModel get ref => InvoiceRefModel(id: id, invoiceNumber: number);

  MoneyPair get realTotal =>
      [for (final l in items) FakeSalesRepo._times(l.real, l.quantity)]
          .fold(FakeSalesRepo._zero, FakeSalesRepo._plus);

  MoneyPair get adjustedTotal =>
      [for (final l in items) FakeSalesRepo._times(l.adjusted, l.quantity)]
          .fold(FakeSalesRepo._zero, FakeSalesRepo._plus);

  MoneyPair get due => status == InvoiceStatus.draft
      ? adjustedTotal
      : FakeSalesRepo._minus(adjustedTotal, paid);

  PaymentStatus get paymentStatus {
    if (paid.usd.isZero) return PaymentStatus.unpaid;
    return due.usd.units <= 0 ? PaymentStatus.paid : PaymentStatus.partial;
  }
}

final class _Return {
  new({
    required this.id,
    required this.invoiceId,
    required this.invoiceNumber,
    required this.processedBy,
    required this.returnedAt,
    this.customer,
  });

  final int id;
  final int invoiceId;
  final String invoiceNumber;
  final CustomerModel? customer;
  final ({int id, String name}) processedBy;
  final DateTime returnedAt;
  final items = <({_Item line, int quantity})>[];
  bool deferred = true;
  int? reissuedInvoiceId;
  String? reason;
  MoneyPair debtReduced = FakeSalesRepo._zero;
  MoneyPair storeCredit = FakeSalesRepo._zero;
  ({MoneyPair pair, MoneyCurrency currency, PaymentMethod method})? refund;

  MoneyPair get total => [
    for (final (:line, :quantity) in items)
      FakeSalesRepo._times(line.adjusted, quantity),
  ].fold(FakeSalesRepo._zero, FakeSalesRepo._plus);

  void also(void Function(_Return) f) => f(this);
}
