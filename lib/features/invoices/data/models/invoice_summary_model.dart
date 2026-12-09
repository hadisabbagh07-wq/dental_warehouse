import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'invoice_summary_model.freezed.dart';

/// One row of the invoices list.
@freezed
abstract class InvoiceSummaryModel with _$InvoiceSummaryModel {
  const factory({
    required SaleInvoiceId id,
    required String number,
    required DateTime createdAt,
    required Currency currency,
    required PaymentType paymentType,
    required Money total,
    required ReturnStatus returnStatus,

    /// Null for "زبون نقدي".
    InvoiceCustomerModel? customer,
  }) = _InvoiceSummaryModel;
}

/// One page of the invoices list.
@freezed
abstract class InvoicePageModel with _$InvoicePageModel {
  const factory({
    required List<InvoiceSummaryModel> invoices,
    required int page,
    required bool hasMore,
  }) = _InvoicePageModel;
}

/// What the invoices list asks for (D8 as changed by Saleh): a day by
/// default (today); a [text] search (number or customer name) looks at
/// every date.
@freezed
abstract class InvoiceListQueryModel with _$InvoiceListQueryModel {
  const factory({
    /// The day shown, in the device's local time. Ignored while [text]
    /// is set.
    required DateTime day,
    @Default('') String text,
    @Default({}) Set<PaymentType> types,

    /// `partial` and `full` only; `none` is "no filter".
    @Default({}) Set<ReturnStatus> statuses,
    @Default(1) int page,
  }) = _InvoiceListQueryModel;

  const new _();

  /// A search runs across every date.
  bool get searchesAllDates => text.trim().isNotEmpty;
}
