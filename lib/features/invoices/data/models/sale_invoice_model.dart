import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_invoice_model.freezed.dart';

/// A sales invoice's server id.
extension type const SaleInvoiceId(int value);

/// The customer as named on an invoice (a snapshot of the name).
@freezed
abstract class InvoiceCustomerModel with _$InvoiceCustomerModel {
  const factory({required CustomerId id, required String name}) =
      _InvoiceCustomerModel;
}

/// One saved line. Every amount is in the invoice currency.
@freezed
abstract class SaleInvoiceLineModel with _$SaleInvoiceLineModel {
  const factory({
    required ProductId productId,

    /// The product's name and unit when sold (for the receipt).
    required String name,
    required String unit,
    required int quantity,
    required Money unitPrice,

    /// The tier price at the invoice's rate when saved (the snapshot).
    required Money basePrice,
    required Money total,
  }) = _SaleInvoiceLineModel;

  const new _();

  /// "سعر معدّل": sold at a price typed in the invoice.
  bool get overridden => unitPrice != basePrice;
}

/// A saved sales invoice. Never edited: returns and corrections are
/// separate documents (Phase 4b).
@freezed
abstract class SaleInvoiceModel with _$SaleInvoiceModel {
  const factory({
    required SaleInvoiceId id,

    /// Shown to people ("S-000501").
    required String number,
    required DateTime createdAt,
    required Currency currency,
    required PriceTier tier,

    /// The rate locked when the draft started.
    required ExchangeRate rate,
    required PaymentType paymentType,
    required List<SaleInvoiceLineModel> lines,
    required Money total,
    required Money paid,

    /// Added to the customer's debt, in [currency].
    required Money debtAdded,

    /// Null for a cash sale to "زبون نقدي".
    InvoiceCustomerModel? customer,

    /// Who saved it, for the receipt.
    String? createdByName,
  }) = _SaleInvoiceModel;
}
