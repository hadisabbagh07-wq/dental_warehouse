import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_draft_model.freezed.dart';

/// A product on the open sale, with what the screen needs to show it.
@freezed
abstract class SaleDraftLineModel with _$SaleDraftLineModel {
  const factory({
    required ProductId productId,
    required String name,
    required String unit,

    /// USD base prices when added (the snapshot). The cost is there only
    /// in memory for users who may see it; it is never stored.
    required ProductPrices prices,
    required int quantity,
    required int stockAvailable,

    /// In the draft currency; null when the base price applies.
    Money? priceOverride,
  }) = _SaleDraftLineModel;

  const new _();

  InvoiceLine toInvoiceLine() => InvoiceLine(
    productId: productId.value,
    prices: prices,
    quantity: quantity,
    stockAvailable: stockAvailable,
    priceOverride: priceOverride,
  );
}

/// The one open sale of a user on this device (D5), kept in Hive on every
/// change and cleared only after the server saved it.
@freezed
abstract class SaleDraftModel with _$SaleDraftModel {
  const factory({
    /// Generated once per draft and sent with every save attempt, so a
    /// retried save can never create a second invoice.
    required String idempotencyKey,
    required Currency currency,
    required PriceTier tier,

    /// Locked when the draft started (D3).
    required ExchangeRate rate,
    required DateTime startedAt,
    @Default(<SaleDraftLineModel>[]) List<SaleDraftLineModel> lines,
    InvoiceCustomerModel? customer,
  }) = _SaleDraftModel;
}
