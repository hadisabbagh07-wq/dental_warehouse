import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';

/// Debts the fake customers already carry, so the credit warning shows in
/// fake-data runs: Laila owes $650 of her $800, Ahmad 400,000 of his
/// 1,000,000 ل.س, and Sami is already $20 over his $500.
final Map<(CustomerId, Currency), Money> fakeCustomerDebts = {
  (const CustomerId(2), Currency.usd): const Money.usdCents(65000),
  (const CustomerId(3), Currency.syp): const Money.syp(400000),
  (const CustomerId(5), Currency.usd): const Money.usdCents(52000),
};

/// In-memory sales invoices that answer like the server: the same checks,
/// error codes and idempotency (docs/api_contract.md). A saved sale lowers
/// the stock of the fake catalog and adds to the customer's debt.
final class FakeInvoicesRepo implements InvoiceCreator, CustomerCreditRepo {
  new({
    required this._permissions,
    required this._catalog,
    CustomerModel? Function(CustomerId id)? customers,
    Map<(CustomerId, Currency), Money>? debts,
    this.serverRate = 13000,
    DateTime Function()? clock,
    this.createdByName,
    this.latency = const Duration(milliseconds: 400),
  }) : _customers = customers ?? _seeded,
       _debts = {...(debts ?? fakeCustomerDebts)},
       _clock = clock ?? DateTime.now;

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

  static CustomerModel? _seeded(CustomerId id) =>
      fakeCustomers.where((c) => c.id == id).firstOrNull;

  /// What a customer owes in [currency] (for tests and fake runs).
  Money debtOf(CustomerId id, Currency currency) =>
      _debts[(id, currency)] ?? Money.zero(currency);

  Future<ApiError?> _call() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) return const ApiError(ApiErrorType.network);
    if (!(await _permissions()).contains(Permission.createSalesInvoice)) {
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
    final limit = switch (currency) {
      Currency.usd => customer.creditLimit?.usd,
      Currency.syp => customer.creditLimit?.syp,
    };
    if (limit == null) return const Success(CreditStatusModel());
    final seesLimit = (await _permissions()).contains(Permission.viewDebts);
    return Success(
      CreditStatusModel(
        headroom: limit - debtOf(id, currency),
        limit: seesLimit ? limit : null,
      ),
    );
  }
}
