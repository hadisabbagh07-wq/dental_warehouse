import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/business/returns/payment_correction.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_audit_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';

/// Debts the fake customers already carry, so the credit warning shows in
/// fake-data runs: Laila owes $650 of her $800, Ahmad 400,000 of his
/// 1,000,000 ل.س, and Sami is already $20 over his $500.
final Map<(CustomerId, Currency), Money> fakeCustomerDebts = {
  (const CustomerId(2), Currency.usd): const Money.usdCents(65000),
  (const CustomerId(3), Currency.syp): const Money.syp(400000),
  (const CustomerId(5), Currency.usd): const Money.usdCents(52000),
};

/// The old app-side credit limits of the fake customers, kept only so the
/// old sale keeps its credit warning until the server-draft sale replaces
/// it (Laravel has no credit limit, ADR-0005). `null` means no limit.
final Map<(CustomerId, Currency), Money> fakeCreditLimits = {
  (const CustomerId(1), Currency.usd): const Money.usdCents(150000),
  (const CustomerId(1), Currency.syp): const Money.syp(5000000),
  (const CustomerId(2), Currency.usd): const Money.usdCents(80000),
  (const CustomerId(3), Currency.syp): const Money.syp(1000000),
  (const CustomerId(5), Currency.usd): const Money.usdCents(50000),
  (const CustomerId(7), Currency.syp): const Money.syp(3000000),
};

/// In-memory sales invoices that answer like the server: the same checks,
/// error codes and idempotency (docs/api_contract.md). A saved sale lowers
/// the stock of the fake catalog and adds to the customer's debt.
final class FakeInvoicesRepo
    implements
        InvoiceCreator,
        CustomerCreditRepo,
        InvoiceReader,
        ReturnCreator,
        PaymentCorrector,
        InvoiceAuditReader {
  new({
    required this._permissions,
    required this._catalog,
    CustomerModel? Function(CustomerId id)? customers,
    Map<(CustomerId, Currency), Money>? debts,
    this.serverRate = 13000,
    DateTime Function()? clock,
    this.createdByName,
    this.latency = const Duration(milliseconds: 400),
    bool seed = true,
    this.pageSize = 20,
  }) : _customers = customers ?? _seeded,
       _debts = {...(debts ?? fakeCustomerDebts)},
       _clock = clock ?? DateTime.now {
    if (seed) _seedHistory();
  }

  final PermissionsLookup _permissions;
  final FakeProductsRepo _catalog;
  final CustomerModel? Function(CustomerId id) _customers;
  final Map<(CustomerId, Currency), Money> _debts;
  final DateTime Function() _clock;
  final Duration latency;

  /// The Super Admin's current rate. Change it to get `rate_changed`.
  int serverRate;

  /// The signed-in user's name, as the server knows it from the token.
  String? Function()? createdByName;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  final Map<String, SaleInvoiceModel> _byKey = {};
  int _nextId = 501;

  /// Every saved invoice by id, with its returns and corrections.
  final Map<int, _Record> _records = {};
  final Map<String, SaleReturnModel> _returnsByKey = {};
  final Map<String, InvoiceDetailsModel> _correctionsByKey = {};
  int _nextLineId = 9001;
  int _nextReturnId = 31;

  /// Rows per page of [list].
  final int pageSize;

  static CustomerModel? _seeded(CustomerId id) =>
      fakeCustomers.where((c) => c.id == id).firstOrNull;

  /// What a customer owes in [currency] (for tests and fake runs).
  Money debtOf(CustomerId id, Currency currency) =>
      _debts[(id, currency)] ?? Money.zero(currency);

  Future<ApiError?> _call([
    Permission needed = Permission.createSalesInvoice,
  ]) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) return const ApiError(ApiErrorType.network);
    if (!(await _permissions()).contains(needed)) {
      return const ApiError(ApiErrorType.permission, statusCode: 403);
    }
    return null;
  }

  @override
  Future<ApiResult<SaleInvoiceModel>> createSale(
    NewSaleModel sale, {
    required String idempotencyKey,
  }) async {
    if (await _call() case final failure?) return Failure(failure);
    if (_byKey[idempotencyKey] case final saved?) return Success(saved);
    if (sale.rate.sypPerUsd != serverRate) {
      return const Failure(
        ApiError(
          ApiErrorType.conflict,
          statusCode: 409,
          code: SaleErrorCodes.rateChanged,
          message: 'تغيّر سعر الصرف. حدّث الأسعار ثم احفظ.',
        ),
      );
    }
    final canSellBelowCost = (await _permissions()).contains(
      Permission.sellBelowCost,
    );
    final codes = <String, String>{};
    final messages = <String, List<String>>{};
    void reject(String field, String code, String message) {
      codes[field] = code;
      messages[field] = [message];
    }

    final customer = sale.customerId == null
        ? null
        : _customers(sale.customerId!);
    if (sale.customerId != null && customer == null) {
      reject(
        'customer_id',
        SaleErrorCodes.customerNotFound,
        'الزبون غير موجود',
      );
    }
    final lines = <SaleInvoiceLineModel>[];
    for (final (i, line) in sale.lines.indexed) {
      final product = _catalog.peek(line.productId);
      if (product == null) {
        reject(
          'lines.$i.product_id',
          SaleErrorCodes.productNotFound,
          'المنتج غير موجود',
        );
        continue;
      }
      if (line.quantity < 1) {
        reject(
          'lines.$i.quantity',
          SaleErrorCodes.invalidQuantity,
          'الكمية يجب أن تكون 1 على الأقل',
        );
      } else if (line.quantity > product.stockQuantity) {
        reject(
          'lines.$i.quantity',
          SaleErrorCodes.insufficientStock,
          'الكمية أكبر من المتوفر (${product.stockQuantity})',
        );
      }
      final cost = product.prices.wholesale;
      if (cost != null &&
          !canSellBelowCost &&
          line.unitPrice < sale.rate.convert(cost, sale.currency)) {
        reject(
          'lines.$i.unit_price_minor',
          SaleErrorCodes.belowCost,
          'السعر أقل من المسموح',
        );
      }
      lines.add(
        SaleInvoiceLineModel(
          productId: product.id,
          name: product.name,
          unit: product.unit,
          quantity: line.quantity,
          unitPrice: line.unitPrice,
          // The server's own snapshot of the base price.
          basePrice: sale.rate.convert(
            product.prices.of(sale.tier)!,
            sale.currency,
          ),
          total: line.unitPrice.times(line.quantity),
        ),
      );
    }
    final total = Money.sum(sale.currency, lines.map((l) => l.total));
    PaymentSettled? settled;
    switch (settlePayment(
      sale.payment,
      total: total,
      hasCustomer: sale.customerId != null,
    )) {
      case final PaymentSettled s:
        settled = s;
      case PaymentRejected(:final issues):
        if (issues.contains(PaymentIssue.customerRequired)) {
          reject(
            'customer_id',
            SaleErrorCodes.customerRequired,
            'اختر زبوناً لتسجيل الدين',
          );
        }
        if (issues.contains(PaymentIssue.paidNotPositive) ||
            issues.contains(PaymentIssue.paidNotBelowTotal)) {
          reject(
            'payment.paid_minor',
            SaleErrorCodes.paidInvalid,
            'المبلغ المدفوع يجب أن يكون أكبر من صفر وأقل من الإجمالي',
          );
        }
    }
    if (sale.lines.isEmpty) {
      reject('lines', SaleErrorCodes.noLines, 'أضف منتجاً واحداً على الأقل');
    }
    if (codes.isNotEmpty || settled == null) {
      return Failure(
        ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          code: SaleErrorCodes.invalidSale,
          message: 'تعذّر حفظ الفاتورة',
          fieldErrors: messages,
          fieldCodes: codes,
        ),
      );
    }
    for (final line in lines) {
      _catalog.takeStock(line.productId, line.quantity);
    }
    if (customer != null && settled.debtAdded.isPositive) {
      final key = (customer.id, sale.currency);
      _debts[key] = debtOf(customer.id, sale.currency) + settled.debtAdded;
    }
    final id = _nextId++;
    final invoice = SaleInvoiceModel(
      id: SaleInvoiceId(id),
      number: 'S-${id.toString().padLeft(6, '0')}',
      createdAt: _clock().toUtc(),
      currency: sale.currency,
      tier: sale.tier,
      rate: sale.rate,
      paymentType: sale.payment.type,
      lines: List.unmodifiable(lines),
      total: total,
      paid: settled.paid,
      debtAdded: settled.debtAdded,
      customer: customer == null
          ? null
          : InvoiceCustomerModel(id: customer.id, name: customer.name),
      createdByName: createdByName?.call(),
    );
    _byKey[idempotencyKey] = invoice;
    _keep(invoice);
    return Success(invoice);
  }

  @override
  Future<ApiResult<CreditStatusModel>> creditStatus(
    CustomerId id,
    Currency currency,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    final customer = _customers(id);
    if (customer == null) {
      return const Failure(ApiError(ApiErrorType.notFound, statusCode: 404));
    }
    final limit = fakeCreditLimits[(customer.id, currency)];
    if (limit == null) return const Success(CreditStatusModel());
    final seesLimit = (await _permissions()).contains(Permission.viewDebts);
    return Success(
      CreditStatusModel(
        headroom: limit - debtOf(id, currency),
        limit: seesLimit ? limit : null,
      ),
    );
  }

  // ---- Phase 4b: reading, returns, corrections, audit ----

  void _keep(SaleInvoiceModel invoice, {List<int>? returned}) {
    _records[invoice.id.value] = _Record(
      invoice: invoice,
      lineIds: [for (final _ in invoice.lines) _nextLineId++],
      returned: returned ?? [for (final _ in invoice.lines) 0],
      remainingDebt: invoice.debtAdded,
    );
  }

  @override
  Future<ApiResult<InvoicePageModel>> list(InvoiceListQueryModel query) async {
    if (await _call() case final failure?) return Failure(failure);
    final text = query.text.trim();
    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    final rows = [
      for (final r in _records.values)
        if ((text.isEmpty
                ? sameDay(r.invoice.createdAt.toLocal(), query.day)
                : r.invoice.number.contains(text) ||
                      (r.invoice.customer?.name.contains(text) ?? false)) &&
            (query.types.isEmpty ||
                query.types.contains(r.invoice.paymentType)) &&
            (query.statuses.isEmpty || query.statuses.contains(r.status)))
          r,
    ]..sort((a, b) => b.invoice.createdAt.compareTo(a.invoice.createdAt));
    final page = query.page < 1 ? 1 : query.page;
    final start = (page - 1) * pageSize;
    return Success(
      InvoicePageModel(
        page: page,
        hasMore: rows.length > start + pageSize,
        invoices: [
          for (final r in rows.skip(start).take(pageSize)) r.summary(),
        ],
      ),
    );
  }

  @override
  Future<ApiResult<InvoiceDetailsModel>> details(SaleInvoiceId id) async {
    if (await _call() case final failure?) return Failure(failure);
    final record = _records[id.value];
    if (record == null) {
      return const Failure(ApiError(ApiErrorType.notFound, statusCode: 404));
    }
    return Success(record.details());
  }

  @override
  Future<ApiResult<SaleReturnModel>> createReturn(
    SaleInvoiceId invoice,
    List<ReturnPick> picks, {
    required String idempotencyKey,
  }) async {
    if (await _call(Permission.createReturn) case final failure?) {
      return Failure(failure);
    }
    if (_returnsByKey[idempotencyKey] case final done?) return Success(done);
    final record = _records[invoice.value];
    if (record == null) {
      return const Failure(ApiError(ApiErrorType.notFound, statusCode: 404));
    }
    switch (ReturnCalculator.settle(record.details().toReturnable(), picks)) {
      case ReturnRejected(:final lines, :final nothingPicked):
        final codes = <String, String>{
          if (nothingPicked) 'lines': ReturnErrorCodes.nothingPicked,
          for (final (i, p) in picks.indexed)
            if (lines.containsKey(p.lineId))
              'lines.$i.quantity': ReturnErrorCodes.overReturn,
        };
        return Failure(
          ApiError(
            ApiErrorType.validation,
            statusCode: 422,
            code: ReturnErrorCodes.invalidReturn,
            message: 'تعذّر الإرجاع',
            fieldCodes: codes,
            fieldErrors: {
              for (final f in codes.keys) f: ['الكمية أكبر مما يمكن إرجاعه'],
            },
          ),
        );
      case final ReturnSettled settled:
        for (final (i, l) in record.invoice.lines.indexed) {
          final q = settled.quantities[record.lineIds[i]] ?? 0;
          if (q == 0) continue;
          record.returned[i] += q;
          _catalog.takeStock(l.productId, -q);
        }
        record.remainingDebt -= settled.debtReduction;
        if (record.invoice.customer case final c?
            when settled.debtReduction.isPositive) {
          final key = (c.id, record.invoice.currency);
          _debts[key] = debtOf(c.id, key.$2) - settled.debtReduction;
        }
        final id = _nextReturnId++;
        final done = SaleReturnModel(
          id: id,
          number: 'R-${id.toString().padLeft(6, '0')}',
          createdAt: _clock().toUtc(),
          lines: [
            for (final MapEntry(key: lineId, value: q)
                in settled.quantities.entries)
              SaleReturnLineModel(lineId: lineId, quantity: q),
          ],
          amount: settled.amount,
          debtReduction: settled.debtReduction,
          cashRefund: settled.cashRefund,
          createdByName: createdByName?.call(),
        );
        record.returns.add(done);
        _returnsByKey[idempotencyKey] = done;
        return Success(done);
    }
  }

  @override
  Future<ApiResult<InvoiceDetailsModel>> correctPayment(
    SaleInvoiceId invoice,
    PaymentPlan payment, {
    required String reason,
    required String idempotencyKey,
  }) async {
    if (await _call(Permission.correctPayment) case final failure?) {
      return Failure(failure);
    }
    if (_correctionsByKey[idempotencyKey] case final done?) {
      return Success(done);
    }
    final record = _records[invoice.value];
    if (record == null) {
      return const Failure(ApiError(ApiErrorType.notFound, statusCode: 404));
    }
    final now = record.details();
    switch (PaymentCorrection.apply(
      now.toCorrectable(),
      payment,
      reason: reason,
    )) {
      case CorrectionRejected(:final issues, payment: final paymentIssues):
        final codes = <String, String>{
          if (issues.contains(CorrectionIssue.reasonRequired))
            'reason': ReturnErrorCodes.reasonRequired,
          if (issues.contains(CorrectionIssue.hasReturns))
            'invoice': ReturnErrorCodes.hasReturns,
          if (issues.contains(CorrectionIssue.unchanged))
            'payment.type': ReturnErrorCodes.unchanged,
          if (paymentIssues.contains(PaymentIssue.customerRequired))
            'customer_id': ReturnErrorCodes.customerRequired,
          if (paymentIssues.contains(PaymentIssue.paidNotPositive) ||
              paymentIssues.contains(PaymentIssue.paidNotBelowTotal))
            'payment.paid_minor': ReturnErrorCodes.paidInvalid,
        };
        return Failure(
          ApiError(
            ApiErrorType.validation,
            statusCode: 422,
            code: ReturnErrorCodes.invalidCorrection,
            message: 'تعذّر تصحيح طريقة الدفع',
            fieldCodes: codes,
            fieldErrors: {
              for (final f in codes.keys) f: ['قيمة غير صالحة'],
            },
          ),
        );
      case final CorrectionAccepted accepted:
        final before = record.invoice;
        record
          ..invoice = before.copyWith(
            paymentType: payment.type,
            paid: accepted.after.paid,
            debtAdded: accepted.after.debtAdded,
          )
          ..remainingDebt = accepted.after.debtAdded
          ..audit.add(
            InvoiceAuditEntryModel(
              at: _clock().toUtc(),
              byName: createdByName?.call() ?? '',
              reason: accepted.reason,
              before: PaymentSnapshotModel(
                type: before.paymentType,
                paid: before.paid,
                debtAdded: before.debtAdded,
              ),
              after: PaymentSnapshotModel(
                type: payment.type,
                paid: accepted.after.paid,
                debtAdded: accepted.after.debtAdded,
              ),
            ),
          );
        if (before.customer case final c?) {
          final key = (c.id, before.currency);
          _debts[key] = debtOf(c.id, before.currency) + accepted.debtChange;
        }
        final done = record.details();
        _correctionsByKey[idempotencyKey] = done;
        return Success(done);
    }
  }

  @override
  Future<ApiResult<List<InvoiceAuditEntryModel>>> audit(
    SaleInvoiceId invoice,
  ) async {
    if (await _call(Permission.correctPayment) case final failure?) {
      return Failure(failure);
    }
    final record = _records[invoice.value];
    if (record == null) {
      return const Failure(ApiError(ApiErrorType.notFound, statusCode: 404));
    }
    return Success(List.unmodifiable(record.audit));
  }

  /// Sales from the past days, so the invoices list has something to show
  /// in fake runs (D8: today by default, older ones by search). They never
  /// touch the stock or the debts above; numbers stay below S-000501.
  static final _seedRate = ExchangeRate(13000);

  void _seedHistory() {
    final now = _clock().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    SaleInvoiceLineModel line(
      int productId,
      int quantity,
      Currency currency, {
      Money? price,
    }) {
      final p = _catalog.peek(ProductId(productId))!;
      final base = _seedRate.convert(p.prices.retail, currency);
      final unit = price ?? base;
      return SaleInvoiceLineModel(
        productId: p.id,
        name: p.name,
        unit: p.unit,
        quantity: quantity,
        unitPrice: unit,
        basePrice: base,
        total: unit.times(quantity),
      );
    }

    void add(
      int id,
      DateTime at,
      Currency currency,
      PaymentType type,
      List<SaleInvoiceLineModel> lines, {
      CustomerId? customer,
      Money? paid,
    }) {
      final total = Money.sum(currency, lines.map((l) => l.total));
      final paidNow = switch (type) {
        PaymentType.cash => total,
        PaymentType.credit => Money.zero(currency),
        PaymentType.partial => paid!,
      };
      final c = customer == null ? null : _customers(customer);
      _keep(
        SaleInvoiceModel(
          id: SaleInvoiceId(id),
          number: 'S-${id.toString().padLeft(6, '0')}',
          createdAt: at,
          currency: currency,
          tier: PriceTier.retail,
          rate: _seedRate,
          paymentType: type,
          lines: lines,
          total: total,
          paid: paidNow,
          debtAdded: total - paidNow,
          customer: c == null
              ? null
              : InvoiceCustomerModel(id: c.id, name: c.name),
          createdByName: 'سامر الخطيب',
        ),
      );
    }

    const syp = Currency.syp;
    const usd = Currency.usd;
    add(
      495,
      today.subtract(const Duration(days: 12, hours: -11)),
      usd,
      PaymentType.credit,
      [line(11, 2, usd)],
      customer: const CustomerId(2),
    );
    add(
      496,
      today.subtract(const Duration(days: 3, hours: -10)),
      syp,
      PaymentType.cash,
      [line(1, 1, syp)],
    );
    add(
      497,
      today.subtract(const Duration(days: 1, hours: -12)),
      syp,
      PaymentType.partial,
      [line(1, 2, syp)],
      customer: const CustomerId(3),
      paid: const Money.syp(900000),
    );
    add(
      498,
      today.subtract(const Duration(days: 1, hours: -14)),
      syp,
      PaymentType.cash,
      [line(11, 4, syp)],
    );
    // One of the four came back the same day: cash refund.
    final r498 = _records[498]!;
    r498.returned[0] = 1;
    r498.returns.add(
      SaleReturnModel(
        id: 30,
        number: 'R-000030',
        createdAt: today.subtract(const Duration(days: 1, hours: -15)),
        lines: [SaleReturnLineModel(lineId: r498.lineIds[0], quantity: 1)],
        amount: r498.invoice.lines[0].unitPrice,
        debtReduction: const Money.zero(syp),
        cashRefund: r498.invoice.lines[0].unitPrice,
        createdByName: 'سامر الخطيب',
      ),
    );
    add(
      499,
      today.add(const Duration(hours: 8, minutes: 40)),
      usd,
      PaymentType.credit,
      [line(2, 1, usd)],
      customer: const CustomerId(2),
    );
    add(
      500,
      today.add(const Duration(hours: 9, minutes: 15)),
      syp,
      PaymentType.cash,
      [line(1, 1, syp), line(11, 2, syp, price: const Money.syp(150000))],
    );
  }
}

/// One invoice the fake server keeps: the invoice as it stands, its
/// line ids, what came back and what is still owed.
final class _Record {
  new({
    required this.invoice,
    required this.lineIds,
    required this.returned,
    required this.remainingDebt,
  });

  SaleInvoiceModel invoice;
  final List<int> lineIds;
  final List<int> returned;
  Money remainingDebt;
  final List<SaleReturnModel> returns = [];
  final List<InvoiceAuditEntryModel> audit = [];

  ReturnStatus get status => details().returnStatus;

  InvoiceDetailsModel details() => InvoiceDetailsModel(
    invoice: invoice,
    remainingDebt: remainingDebt,
    returns: List.unmodifiable(returns),
    corrected: audit.isNotEmpty,
    lines: [
      for (final (i, id) in lineIds.indexed)
        InvoiceLineStateModel(lineId: id, returnedQuantity: returned[i]),
    ],
  );

  InvoiceSummaryModel summary() => InvoiceSummaryModel(
    id: invoice.id,
    number: invoice.number,
    createdAt: invoice.createdAt,
    currency: invoice.currency,
    paymentType: invoice.paymentType,
    total: invoice.total,
    returnStatus: status,
    customer: invoice.customer,
  );
}
