import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_envelope_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_invoice_request.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'invoices_web_services.g.dart';

/// Laravel sales-invoice endpoints (docs/api_contract.md).
@RestApi()
abstract class InvoicesWebServices {
  factory(Dio dio) = _InvoicesWebServices;

  /// [idempotencyKey] is the draft's key: the server answers a repeated
  /// key with the invoice it already made, and `RetryInterceptor` may
  /// resend this POST on a timeout because of it.
  @POST(EndPoints.salesInvoices)
  Future<SaleInvoiceEnvelopeModel> createSale(
    @Header(RetryInterceptor.idempotencyHeader) String idempotencyKey,
    @Body() SaleInvoiceRequest body,
  );

  /// [currency] is `SYP` or `USD`.
  @GET(EndPoints.customerCreditStatus)
  Future<CreditStatusResponseModel> creditStatus(
    @Path('id') int customerId,
    @Query('currency') String currency,
  );
}
