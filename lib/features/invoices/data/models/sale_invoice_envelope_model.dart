import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_response_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_invoice_envelope_model.freezed.dart';
part 'sale_invoice_envelope_model.g.dart';

/// Response of `POST /sales-invoices`: `{ "data": sale_invoice }`.
@freezed
abstract class SaleInvoiceEnvelopeModel with _$SaleInvoiceEnvelopeModel {
  const factory({required SaleInvoiceResponseModel data}) =
      _SaleInvoiceEnvelopeModel;

  factory fromJson(Map<String, Object?> json) =>
      _$SaleInvoiceEnvelopeModelFromJson(json);
}
