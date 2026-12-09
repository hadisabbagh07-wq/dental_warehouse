import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_response_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_draft_record_model.freezed.dart';
part 'sale_draft_record_model.g.dart';

/// How a [SaleDraftModel] is stored in Hive. There is no cost field at all:
/// a cost price can never reach the device's storage.
@freezed
abstract class SaleDraftRecordModel with _$SaleDraftRecordModel {
  const factory({
    /// Bumped when the shape changes; another version means "no draft".
    required int v,
    @JsonKey(name: 'idempotency_key') required String idempotencyKey,
    required String currency,
    @JsonKey(name: 'price_tier') required String priceTier,
    @JsonKey(name: 'exchange_rate') required int exchangeRate,
    @JsonKey(name: 'started_at') required String startedAt,
    required List<SaleDraftLineRecordModel> lines,
    InvoiceCustomerResponseModel? customer,
  }) = _SaleDraftRecordModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$SaleDraftRecordModelFromJson(json);

  factory fromDraft(SaleDraftModel d) => SaleDraftRecordModel(
    v: version,
    idempotencyKey: d.idempotencyKey,
    currency: d.currency.code,
    priceTier: d.tier.name,
    exchangeRate: d.rate.sypPerUsd,
    startedAt: d.startedAt.toUtc().toIso8601String(),
    customer: d.customer == null
        ? null
        : InvoiceCustomerResponseModel(
            id: d.customer!.id.value,
            name: d.customer!.name,
          ),
    lines: [
      for (final l in d.lines)
        SaleDraftLineRecordModel(
          productId: l.productId.value,
          name: l.name,
          unit: l.unit,
          retailUsdCents: l.prices.retail.minorUnits,
          studentUsdCents: l.prices.student.minorUnits,
          quantity: l.quantity,
          stock: l.stockAvailable,
          overrideMinor: l.priceOverride?.minorUnits,
        ),
    ],
  );

  static const version = 1;

  /// Throws [InvalidDataException] (or a parse error) for anything the
  /// app cannot trust; the store then treats it as "no draft".
  SaleDraftModel toDraft() {
    final cur = currencyFromCode(currency);
    final tier = switch (priceTier) {
      'retail' => PriceTier.retail,
      'student' => PriceTier.student,
      _ => null,
    };
    final started = DateTime.tryParse(startedAt);
    if (v != version ||
        cur == null ||
        tier == null ||
        started == null ||
        exchangeRate <= 0 ||
        idempotencyKey.isEmpty) {
      throw const InvalidDataException('unreadable sale draft');
    }
    final draftLines = <SaleDraftLineModel>[];
    for (final l in lines) {
      final prices = ProductPrices.validate(
        retail: Money.usdCents(l.retailUsdCents),
        student: Money.usdCents(l.studentUsdCents),
      );
      if (prices == null || l.productId <= 0) {
        throw const InvalidDataException('unreadable sale draft line');
      }
      draftLines.add(
        SaleDraftLineModel(
          productId: ProductId(l.productId),
          name: l.name,
          unit: l.unit,
          prices: prices,
          quantity: l.quantity,
          stockAvailable: l.stock,
          priceOverride: l.overrideMinor == null
              ? null
              : Money(l.overrideMinor!, cur),
        ),
      );
    }
    return SaleDraftModel(
      idempotencyKey: idempotencyKey,
      currency: cur,
      tier: tier,
      rate: ExchangeRate(exchangeRate),
      startedAt: started.toUtc(),
      lines: List.unmodifiable(draftLines),
      customer: customer == null
          ? null
          : InvoiceCustomerModel(
              id: CustomerId(customer!.id),
              name: customer!.name,
            ),
    );
  }
}

@freezed
abstract class SaleDraftLineRecordModel with _$SaleDraftLineRecordModel {
  const factory({
    @JsonKey(name: 'product_id') required int productId,
    required String name,
    required String unit,
    @JsonKey(name: 'retail_usd_cents') required int retailUsdCents,
    @JsonKey(name: 'student_usd_cents') required int studentUsdCents,
    required int quantity,
    required int stock,
    @JsonKey(name: 'override_minor') int? overrideMinor,
  }) = _SaleDraftLineRecordModel;

  factory fromJson(Map<String, Object?> json) =>
      _$SaleDraftLineRecordModelFromJson(json);
}
