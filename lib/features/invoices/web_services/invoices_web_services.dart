import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_read_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_envelope_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoice_actions_request.dart';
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

  /// [date] is `YYYY-MM-DD` and is left out while [q] is set: a search
  /// looks at every date (D8). [types] are payment types, [statuses]
  /// `partially_returned` / `returned`; both are sent as `type[]=..`.
  @GET(EndPoints.salesInvoices)
  Future<InvoicePageResponseModel> list({
    @Query('date') String? date,
    @Query('q') String? q,
    @Query('type[]') List<String>? types,
    @Query('status[]') List<String>? statuses,
    @Query('page') int page = 1,
  });

  @GET(EndPoints.salesInvoice)
  Future<InvoiceDetailsEnvelopeModel> details(@Path('id') int id);

  /// Safe to resend with the same [idempotencyKey]: the server answers
  /// with the return it already made.
  @POST(EndPoints.salesInvoiceReturns)
  Future<SaleReturnEnvelopeModel> createReturn(
    @Path('id') int id,
    @Header(RetryInterceptor.idempotencyHeader) String idempotencyKey,
    @Body() SaleReturnRequest body,
  );

  /// Safe to resend with the same [idempotencyKey].
  @POST(EndPoints.salesInvoiceCorrections)
  Future<InvoiceDetailsEnvelopeModel> correctPayment(
    @Path('id') int id,
    @Header(RetryInterceptor.idempotencyHeader) String idempotencyKey,
    @Body() PaymentCorrectionRequest body,
  );

  @GET(EndPoints.salesInvoiceAudit)
  Future<InvoiceAuditPageResponseModel> audit(@Path('id') int id);
}
