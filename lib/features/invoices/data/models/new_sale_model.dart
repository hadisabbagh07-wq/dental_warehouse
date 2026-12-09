import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'new_sale_model.freezed.dart';

/// One line to save, priced by [InvoiceCalculator].
@freezed
abstract class NewSaleLineModel with _$NewSaleLineModel {
  const factory({
    required ProductId productId,
    required int quantity,
    required Money unitPrice,
    required Money basePrice,
  }) = _NewSaleLineModel;
}

/// What `InvoiceCreator.createSale` sends: a draft that is already priced
/// and checked on the device. The server checks it again.
@freezed
abstract class NewSaleModel with _$NewSaleModel {
  const factory({
    required Currency currency,
    required PriceTier tier,
    required ExchangeRate rate,
    required PaymentPlan payment,
    required List<NewSaleLineModel> lines,
    CustomerId? customerId,
  }) = _NewSaleModel;

  /// From the calculator's result, so the figures sent are exactly the
  /// ones the user saw.
  factory fromTotals(
    InvoiceTotals totals, {
    required InvoiceCalculator calculator,
    required PaymentPlan payment,
    CustomerId? customerId,
  }) => NewSaleModel(
    currency: calculator.currency,
    tier: calculator.tier,
    rate: calculator.rate,
    payment: payment,
    customerId: customerId,
    lines: [
      for (final l in totals.lines)
        NewSaleLineModel(
          productId: ProductId(l.line.productId),
          quantity: l.line.quantity,
          unitPrice: l.unitPrice,
          basePrice: l.basePrice,
        ),
    ],
  );
}
