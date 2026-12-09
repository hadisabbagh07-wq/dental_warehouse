import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_invoice_response_model.freezed.dart';
part 'sale_invoice_response_model.g.dart';

/// The `sale_invoice` object of the API (docs/api_contract.md). Amounts
/// are minor units of `currency`.
@freezed
abstract class SaleInvoiceResponseModel with _$SaleInvoiceResponseModel {
  const factory({
    required int id,
    required String number,
    @JsonKey(name: 'created_at') required String createdAt,
    required String currency,
    @JsonKey(name: 'price_tier') required String priceTier,
    @JsonKey(name: 'exchange_rate') required int exchangeRate,
    @JsonKey(name: 'payment_type') required String paymentType,
    @JsonKey(name: 'total_minor') required int totalMinor,
    @JsonKey(name: 'paid_minor') required int paidMinor,
    @JsonKey(name: 'debt_added_minor') required int debtAddedMinor,
    required List<SaleInvoiceLineResponseModel> lines,
    InvoiceCustomerResponseModel? customer,
    @JsonKey(name: 'created_by_name') String? createdByName,
  }) = _SaleInvoiceResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$SaleInvoiceResponseModelFromJson(json);

  factory fromInvoice(SaleInvoiceModel i) => SaleInvoiceResponseModel(
    id: i.id.value,
    number: i.number,
    createdAt: i.createdAt.toUtc().toIso8601String(),
    currency: i.currency.code,
    priceTier: i.tier.name,
    exchangeRate: i.rate.sypPerUsd,
    paymentType: i.paymentType.name,
    totalMinor: i.total.minorUnits,
    paidMinor: i.paid.minorUnits,
    debtAddedMinor: i.debtAdded.minorUnits,
    customer: i.customer == null
        ? null
        : InvoiceCustomerResponseModel(
            id: i.customer!.id.value,
            name: i.customer!.name,
          ),
    createdByName: i.createdByName,
    lines: [
      for (final l in i.lines)
        SaleInvoiceLineResponseModel(
          productId: l.productId.value,
          name: l.name,
          unit: l.unit,
          quantity: l.quantity,
          unitPriceMinor: l.unitPrice.minorUnits,
          basePriceMinor: l.basePrice.minorUnits,
          totalMinor: l.total.minorUnits,
        ),
    ],
  );

  /// Validates at the boundary; throws [InvalidDataException] for values
  /// the app cannot trust: unknown currency, tier or payment type, a
  /// non-positive rate, negative amounts, no lines, or totals that do not
  /// add up.
  SaleInvoiceModel toInvoice() {
    if (id <= 0 || number.trim().isEmpty) {
      throw const InvalidDataException('sale invoice id and number required');
    }
    final created = DateTime.tryParse(createdAt);
    final cur = currencyFromCode(currency);
    final tier = switch (priceTier) {
      'retail' => PriceTier.retail,
      'student' => PriceTier.student,
      _ => null,
    };
    final type = PaymentType.values.asNameMap()[paymentType];
    if (created == null || cur == null || tier == null || type == null) {
      throw const InvalidDataException('sale invoice has an unknown value');
    }
    if (exchangeRate <= 0) {
      throw const InvalidDataException('exchange_rate must be > 0');
    }
    if (lines.isEmpty) throw const InvalidDataException('no lines');
    Money m(int minor) {
      if (minor < 0) throw const InvalidDataException('negative amount');
      return Money(minor, cur);
    }

    final parsed = <SaleInvoiceLineModel>[];
    for (final l in lines) {
      if (l.productId <= 0 || l.quantity < 1 || l.name.trim().isEmpty) {
        throw const InvalidDataException('bad sale invoice line');
      }
      parsed.add(
        SaleInvoiceLineModel(
          productId: ProductId(l.productId),
          name: l.name.trim(),
          unit: l.unit,
          quantity: l.quantity,
          unitPrice: m(l.unitPriceMinor),
          basePrice: m(l.basePriceMinor),
          total: m(l.totalMinor),
        ),
      );
    }
    final total = m(totalMinor);
    final paid = m(paidMinor);
    final debt = m(debtAddedMinor);
    if (Money.sum(cur, parsed.map((l) => l.total)) != total ||
        paid + debt != total) {
      throw const InvalidDataException('sale invoice totals do not add up');
    }
    if (customer case final c? when c.id <= 0 || c.name.trim().isEmpty) {
      throw const InvalidDataException('bad sale invoice customer');
    }
    return SaleInvoiceModel(
      id: SaleInvoiceId(id),
      number: number.trim(),
      createdAt: created.toUtc(),
      currency: cur,
      tier: tier,
      rate: ExchangeRate(exchangeRate),
      paymentType: type,
      lines: List.unmodifiable(parsed),
      total: total,
      paid: paid,
      debtAdded: debt,
      customer: customer == null
          ? null
          : InvoiceCustomerModel(
              id: CustomerId(customer!.id),
              name: customer!.name.trim(),
            ),
      createdByName: createdByName,
    );
  }
}

@freezed
abstract class SaleInvoiceLineResponseModel
    with _$SaleInvoiceLineResponseModel {
  const factory({
    @JsonKey(name: 'product_id') required int productId,
    required String name,
    required String unit,
    required int quantity,
    @JsonKey(name: 'unit_price_minor') required int unitPriceMinor,
    @JsonKey(name: 'base_price_minor') required int basePriceMinor,
    @JsonKey(name: 'total_minor') required int totalMinor,
  }) = _SaleInvoiceLineResponseModel;

  factory fromJson(Map<String, Object?> json) =>
      _$SaleInvoiceLineResponseModelFromJson(json);
}

@freezed
abstract class InvoiceCustomerResponseModel
    with _$InvoiceCustomerResponseModel {
  const factory({required int id, required String name}) =
      _InvoiceCustomerResponseModel;

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceCustomerResponseModelFromJson(json);
}

/// `SYP` / `USD` → [Currency]; null for anything else.
Currency? currencyFromCode(String code) =>
    Currency.values.where((c) => c.code == code).firstOrNull;
