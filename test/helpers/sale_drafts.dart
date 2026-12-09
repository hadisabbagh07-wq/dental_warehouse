import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_products.dart';

ProductModel fakeProduct(int id) =>
    fakeProducts.firstWhere((p) => p.id == ProductId(id));

/// A line for fake product [id], as the sale screen adds it (no cost: the
/// stored draft never has one).
SaleDraftLineModel draftLine(int id, {int quantity = 1, Money? price}) {
  final p = fakeProduct(id);
  return SaleDraftLineModel(
    productId: p.id,
    name: p.name,
    unit: p.unit,
    prices: p.prices.withoutWholesale(),
    quantity: quantity,
    stockAvailable: p.stockQuantity,
    priceOverride: price,
  );
}

/// A saved sale: composite ×2, composite A3 at its stock of 6, and one
/// more product, in SYP at 13,000.
SaleDraftModel savedDraft({
  Currency currency = Currency.syp,
  List<SaleDraftLineModel>? lines,
  InvoiceCustomerModel? customer,
}) => SaleDraftModel(
  idempotencyKey: '0b9e5c1a-6f0d-4c1e-9a55-2f4a8d3b7c61',
  currency: currency,
  tier: PriceTier.retail,
  rate: ExchangeRate(13000),
  startedAt: DateTime.utc(2026, 12, 9, 9, 30),
  customer: customer,
  lines:
      lines ??
      [
        draftLine(1, quantity: 2),
        draftLine(2, quantity: 6),
        draftLine(11, quantity: 3),
      ],
);

const laila = InvoiceCustomerModel(id: CustomerId(2), name: 'د. ليلى حداد');
