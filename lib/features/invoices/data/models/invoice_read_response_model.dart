import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_meta_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_audit_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'invoice_read_response_model.freezed.dart';
part 'invoice_read_response_model.g.dart';

/// The wire names of [ReturnStatus] (`none`, `partially_returned`,
/// `returned`).
String returnStatusToWire(ReturnStatus s) => switch (s) {
  ReturnStatus.none => 'none',
  ReturnStatus.partial => 'partially_returned',
  ReturnStatus.full => 'returned',
};

ReturnStatus? returnStatusFromWire(String s) => switch (s) {
  'none' => ReturnStatus.none,
  'partially_returned' => ReturnStatus.partial,
  'returned' => ReturnStatus.full,
  _ => null,
};

/// One row of `GET /sales-invoices`.
@freezed
abstract class InvoiceSummaryResponseModel with _$InvoiceSummaryResponseModel {
  const factory({
    required int id,
    required String number,
    @JsonKey(name: 'created_at') required String createdAt,
    required String currency,
    @JsonKey(name: 'payment_type') required String paymentType,
    @JsonKey(name: 'total_minor') required int totalMinor,
    @JsonKey(name: 'return_status') required String returnStatus,
    InvoiceCustomerResponseModel? customer,
  }) = _InvoiceSummaryResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceSummaryResponseModelFromJson(json);

  factory fromSummary(InvoiceSummaryModel s) => InvoiceSummaryResponseModel(
    id: s.id.value,
    number: s.number,
    createdAt: s.createdAt.toUtc().toIso8601String(),
    currency: s.currency.code,
    paymentType: s.paymentType.name,
    totalMinor: s.total.minorUnits,
    returnStatus: returnStatusToWire(s.returnStatus),
    customer: s.customer == null
        ? null
        : InvoiceCustomerResponseModel(
            id: s.customer!.id.value,
            name: s.customer!.name,
          ),
  );

  /// Throws [InvalidDataException] for values the app cannot trust.
  InvoiceSummaryModel toSummary() {
    final created = DateTime.tryParse(createdAt);
    final cur = currencyFromCode(currency);
    final type = PaymentType.values.asNameMap()[paymentType];
    final status = returnStatusFromWire(returnStatus);
    if (id <= 0 ||
        number.trim().isEmpty ||
        created == null ||
        cur == null ||
        type == null ||
        status == null ||
        totalMinor < 0) {
      throw const InvalidDataException('bad invoice row');
    }
    return InvoiceSummaryModel(
      id: SaleInvoiceId(id),
      number: number.trim(),
      createdAt: created.toUtc(),
      currency: cur,
      paymentType: type,
      total: Money(totalMinor, cur),
      returnStatus: status,
      customer: _customer(customer),
    );
  }
}

InvoiceCustomerModel? _customer(InvoiceCustomerResponseModel? c) {
  if (c == null) return null;
  if (c.id <= 0 || c.name.trim().isEmpty) {
    throw const InvalidDataException('bad invoice customer');
  }
  return InvoiceCustomerModel(id: CustomerId(c.id), name: c.name.trim());
}

/// `GET /sales-invoices`: `{ data: [...], meta: {...} }`.
@freezed
abstract class InvoicePageResponseModel with _$InvoicePageResponseModel {
  const factory({
    required List<InvoiceSummaryResponseModel> data,
    required PageMetaModel meta,
  }) = _InvoicePageResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$InvoicePageResponseModelFromJson(json);

  InvoicePageModel toPage() {
    meta.check();
    return InvoicePageModel(
      invoices: [for (final r in data) r.toSummary()],
      page: meta.currentPage,
      hasMore: meta.hasMore,
    );
  }
}

/// A line's id and how many came back, in the invoice's line order.
@freezed
abstract class InvoiceLineStateResponseModel
    with _$InvoiceLineStateResponseModel {
  const factory({
    @JsonKey(name: 'line_id') required int lineId,
    @JsonKey(name: 'returned_quantity') required int returnedQuantity,
  }) = _InvoiceLineStateResponseModel;

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceLineStateResponseModelFromJson(json);
}

@freezed
abstract class SaleReturnLineResponseModel with _$SaleReturnLineResponseModel {
  const factory({
    @JsonKey(name: 'line_id') required int lineId,
    required int quantity,
  }) = _SaleReturnLineResponseModel;

  factory fromJson(Map<String, Object?> json) =>
      _$SaleReturnLineResponseModelFromJson(json);
}

/// A return document. Amounts are minor units of the invoice currency.
@freezed
abstract class SaleReturnResponseModel with _$SaleReturnResponseModel {
  const factory({
    required int id,
    required String number,
    @JsonKey(name: 'created_at') required String createdAt,
    required List<SaleReturnLineResponseModel> lines,
    @JsonKey(name: 'amount_minor') required int amountMinor,
    @JsonKey(name: 'debt_reduction_minor') required int debtReductionMinor,
    @JsonKey(name: 'cash_refund_minor') required int cashRefundMinor,
    @JsonKey(name: 'created_by_name') String? createdByName,
  }) = _SaleReturnResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$SaleReturnResponseModelFromJson(json);

  factory fromReturn(SaleReturnModel r) => SaleReturnResponseModel(
    id: r.id,
    number: r.number,
    createdAt: r.createdAt.toUtc().toIso8601String(),
    lines: [
      for (final l in r.lines)
        SaleReturnLineResponseModel(lineId: l.lineId, quantity: l.quantity),
    ],
    amountMinor: r.amount.minorUnits,
    debtReductionMinor: r.debtReduction.minorUnits,
    cashRefundMinor: r.cashRefund.minorUnits,
    createdByName: r.createdByName,
  );

  /// [currency] is the invoice's. Throws [InvalidDataException] when the
  /// split does not add up or a value is out of range.
  SaleReturnModel toReturn(Currency currency) {
    final created = DateTime.tryParse(createdAt);
    if (id <= 0 ||
        number.trim().isEmpty ||
        created == null ||
        lines.isEmpty ||
        amountMinor < 0 ||
        debtReductionMinor < 0 ||
        cashRefundMinor < 0 ||
        debtReductionMinor + cashRefundMinor != amountMinor ||
        lines.any((l) => l.lineId <= 0 || l.quantity < 1)) {
      throw const InvalidDataException('bad sale return');
    }
    return SaleReturnModel(
      id: id,
      number: number.trim(),
      createdAt: created.toUtc(),
      lines: [
        for (final l in lines)
          SaleReturnLineModel(lineId: l.lineId, quantity: l.quantity),
      ],
      amount: Money(amountMinor, currency),
      debtReduction: Money(debtReductionMinor, currency),
      cashRefund: Money(cashRefundMinor, currency),
      createdByName: createdByName,
    );
  }
}

/// `GET /sales-invoices/{id}`: the invoice as it stands, its lines' ids
/// and returned quantities, what it still owes and its returns.
@freezed
abstract class InvoiceDetailsResponseModel with _$InvoiceDetailsResponseModel {
  const factory({
    required SaleInvoiceResponseModel invoice,
    @JsonKey(name: 'line_states')
    required List<InvoiceLineStateResponseModel> lineStates,
    @JsonKey(name: 'remaining_debt_minor') required int remainingDebtMinor,
    @Default([]) List<SaleReturnResponseModel> returns,
    @Default(false) bool corrected,
  }) = _InvoiceDetailsResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceDetailsResponseModelFromJson(json);

  factory fromDetails(InvoiceDetailsModel d) => InvoiceDetailsResponseModel(
    invoice: SaleInvoiceResponseModel.fromInvoice(d.invoice),
    lineStates: [
      for (final l in d.lines)
        InvoiceLineStateResponseModel(
          lineId: l.lineId,
          returnedQuantity: l.returnedQuantity,
        ),
    ],
    remainingDebtMinor: d.remainingDebt.minorUnits,
    returns: [for (final r in d.returns) SaleReturnResponseModel.fromReturn(r)],
    corrected: d.corrected,
  );

  /// Throws [InvalidDataException] when the line states do not match the
  /// lines, a returned quantity is out of range or the debt is negative.
  InvoiceDetailsModel toDetails() {
    final i = invoice.toInvoice();
    if (lineStates.length != i.lines.length || remainingDebtMinor < 0) {
      throw const InvalidDataException('bad invoice details');
    }
    for (final (n, s) in lineStates.indexed) {
      if (s.lineId <= 0 ||
          s.returnedQuantity < 0 ||
          s.returnedQuantity > i.lines[n].quantity) {
        throw const InvalidDataException('bad invoice line state');
      }
    }
    return InvoiceDetailsModel(
      invoice: i,
      lines: [
        for (final s in lineStates)
          InvoiceLineStateModel(
            lineId: s.lineId,
            returnedQuantity: s.returnedQuantity,
          ),
      ],
      remainingDebt: Money(remainingDebtMinor, i.currency),
      returns: [for (final r in returns) r.toReturn(i.currency)],
      corrected: corrected,
    );
  }
}

/// `{ data: invoice_details }`.
@freezed
abstract class InvoiceDetailsEnvelopeModel with _$InvoiceDetailsEnvelopeModel {
  const factory({required InvoiceDetailsResponseModel data}) =
      _InvoiceDetailsEnvelopeModel;

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceDetailsEnvelopeModelFromJson(json);
}

/// `{ data: sale_return }`, read with the invoice's currency.
@freezed
abstract class SaleReturnEnvelopeModel with _$SaleReturnEnvelopeModel {
  const factory({
    required SaleReturnResponseModel data,
    required String currency,
  }) = _SaleReturnEnvelopeModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$SaleReturnEnvelopeModelFromJson(json);

  SaleReturnModel toReturn() {
    final cur = currencyFromCode(currency);
    if (cur == null) throw const InvalidDataException('bad return currency');
    return data.toReturn(cur);
  }
}

@freezed
abstract class PaymentSnapshotResponseModel
    with _$PaymentSnapshotResponseModel {
  const factory({
    @JsonKey(name: 'payment_type') required String paymentType,
    @JsonKey(name: 'paid_minor') required int paidMinor,
    @JsonKey(name: 'debt_added_minor') required int debtAddedMinor,
  }) = _PaymentSnapshotResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$PaymentSnapshotResponseModelFromJson(json);

  factory fromSnapshot(PaymentSnapshotModel s) => PaymentSnapshotResponseModel(
    paymentType: s.type.name,
    paidMinor: s.paid.minorUnits,
    debtAddedMinor: s.debtAdded.minorUnits,
  );

  PaymentSnapshotModel toSnapshot(Currency currency) {
    final type = PaymentType.values.asNameMap()[paymentType];
    if (type == null || paidMinor < 0 || debtAddedMinor < 0) {
      throw const InvalidDataException('bad payment snapshot');
    }
    return PaymentSnapshotModel(
      type: type,
      paid: Money(paidMinor, currency),
      debtAdded: Money(debtAddedMinor, currency),
    );
  }
}

/// One row of `GET /sales-invoices/{id}/audit`.
@freezed
abstract class InvoiceAuditResponseModel with _$InvoiceAuditResponseModel {
  const factory({
    required String at,
    @JsonKey(name: 'by_name') required String byName,
    required String reason,
    required PaymentSnapshotResponseModel before,
    required PaymentSnapshotResponseModel after,
  }) = _InvoiceAuditResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceAuditResponseModelFromJson(json);

  factory fromEntry(InvoiceAuditEntryModel e) => InvoiceAuditResponseModel(
    at: e.at.toUtc().toIso8601String(),
    byName: e.byName,
    reason: e.reason,
    before: PaymentSnapshotResponseModel.fromSnapshot(e.before),
    after: PaymentSnapshotResponseModel.fromSnapshot(e.after),
  );

  InvoiceAuditEntryModel toEntry(Currency currency) {
    final when = DateTime.tryParse(at);
    if (when == null || reason.trim().isEmpty) {
      throw const InvalidDataException('bad audit entry');
    }
    return InvoiceAuditEntryModel(
      at: when.toUtc(),
      byName: byName,
      reason: reason.trim(),
      before: before.toSnapshot(currency),
      after: after.toSnapshot(currency),
    );
  }
}

/// `{ currency, data: [...] }`: entries in the invoice currency.
@freezed
abstract class InvoiceAuditPageResponseModel
    with _$InvoiceAuditPageResponseModel {
  const factory({
    required String currency,
    required List<InvoiceAuditResponseModel> data,
  }) = _InvoiceAuditPageResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceAuditPageResponseModelFromJson(json);

  List<InvoiceAuditEntryModel> toEntries() {
    final cur = currencyFromCode(currency);
    if (cur == null) throw const InvalidDataException('bad audit currency');
    return List.unmodifiable([for (final e in data) e.toEntry(cur)]);
  }
}
