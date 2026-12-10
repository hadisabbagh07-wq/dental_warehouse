import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/returns/payment_correction.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'invoice_details_model.freezed.dart';

/// The server's id of an invoice line and how many of it came back.
@freezed
abstract class InvoiceLineStateModel with _$InvoiceLineStateModel {
  const factory({required int lineId, required int returnedQuantity}) =
      _InvoiceLineStateModel;
}

/// A saved invoice with what happened after: returns, the remaining debt
/// and whether its payment was corrected.
@freezed
abstract class InvoiceDetailsModel with _$InvoiceDetailsModel {
  const factory({
    /// As it stands now: a correction changes its payment type and paid.
    required SaleInvoiceModel invoice,

    /// One per line of [invoice], in the same order.
    required List<InvoiceLineStateModel> lines,

    /// What this invoice still adds to the customer's debt (D8: shown to
    /// everyone; it is on the receipt anyway).
    required Money remainingDebt,
    @Default([]) List<SaleReturnModel> returns,

    /// The payment was corrected at least once (history: correctPayment).
    @Default(false) bool corrected,
  }) = _InvoiceDetailsModel;

  const new _();

  /// What the return rules need (`ReturnCalculator`).
  ReturnableInvoice toReturnable() => ReturnableInvoice(
    currency: invoice.currency,
    rate: invoice.rate,
    remainingDebt: remainingDebt,
    lines: [
      for (final (i, l) in invoice.lines.indexed)
        ReturnableLine(
          lineId: lines[i].lineId,
          unitPrice: l.unitPrice,
          sold: l.quantity,
          returned: lines[i].returnedQuantity,
        ),
    ],
  );

  /// What the correction rules need (`PaymentCorrection`).
  CorrectableInvoice toCorrectable() => CorrectableInvoice(
    total: invoice.total,
    current: PaymentSettled(paid: invoice.paid, debtAdded: invoice.debtAdded),
    hasCustomer: invoice.customer != null,
    hasReturns: returns.isNotEmpty,
  );

  ReturnStatus get returnStatus => toReturnable().status;
}
