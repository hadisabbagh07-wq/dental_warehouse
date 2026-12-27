import 'package:dental_warehouse/core/constants/server/end_points.dart';
import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_scan_model.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'sales_web_services.g.dart';

/// Laravel invoices: the server draft flow, reading, returns and debt
/// payments (docs/api_contract.md). Bodies are the `toJson()` of the
/// requests in `data/requests/`. Only GETs may be retried.
@RestApi()
abstract class SalesWebServices {
  factory(Dio dio) = _SalesWebServices;

  @POST(EndPoints.invoiceDraft)
  Future<BaseResponse<InvoiceModel>> openDraft(
    @Body() Map<String, dynamic> body,
  );

  @POST(EndPoints.invoiceItems)
  Future<BaseResponse<InvoiceModel>> addItem(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @POST(EndPoints.invoiceScan)
  @MultiPart()
  Future<BaseResponse<SaleScanModel>> scan(
    @Path('id') int id,
    @Part(name: 'barcode') String barcode,
    @Part(name: 'quantity') int quantity,
  );

  @POST(EndPoints.invoiceScanConfirm)
  Future<BaseResponse<InvoiceModel>> confirmScan(
    @Path('id') int id,
    @Path('scan') int scan,
    @Body() Map<String, dynamic> body,
  );

  @PATCH(EndPoints.invoiceItem)
  Future<BaseResponse<InvoiceModel>> changeItem(
    @Path('id') int id,
    @Path('item') int item,
    @Body() Map<String, dynamic> body,
  );

  @DELETE(EndPoints.invoiceItem)
  Future<BaseResponse<InvoiceModel>> removeItem(
    @Path('id') int id,
    @Path('item') int item,
  );

  @PATCH(EndPoints.invoice)
  Future<BaseResponse<InvoiceModel>> updateDraft(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @PUT(EndPoints.invoicePrices)
  Future<BaseResponse<InvoiceModel>> editPrices(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @POST(EndPoints.invoiceFinalize)
  Future<BaseResponse<InvoiceModel>> finalize(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @POST(EndPoints.invoiceCancel)
  Future<BaseResponse<InvoiceModel>> cancel(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @GET(EndPoints.invoices)
  Future<BaseResponse<PageData<InvoiceModel>>> invoices(
    @Queries() Map<String, dynamic> query,
  );

  @GET(EndPoints.invoice)
  Future<BaseResponse<InvoiceModel>> invoice(@Path('id') int id);

  /// [number] must already be URL-encoded (one path segment).
  @GET(EndPoints.invoiceByNumber)
  Future<BaseResponse<InvoiceModel>> byNumber(@Path('number') String number);

  @POST(EndPoints.invoiceItemReturn)
  Future<BaseResponse<ReturnTapModel>> returnItem(
    @Path('id') int id,
    @Path('item') int item,
    @Body() Map<String, dynamic> body,
  );

  @POST(EndPoints.invoiceReissue)
  Future<BaseResponse<InvoiceModel>> reissue(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @GET(EndPoints.invoiceReturns)
  Future<BaseResponse<List<ReturnModel>>> returnsOf(@Path('id') int id);

  @POST(EndPoints.invoicePayments)
  Future<BaseResponse<PaymentModel>> pay(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @PATCH(EndPoints.invoicePaymentStatus)
  Future<BaseResponse<InvoiceModel>> paymentStatus(
    @Path('id') int id,
    @Body() Map<String, dynamic> body,
  );

  @GET(EndPoints.customerAccount)
  Future<BaseResponse<CustomerAccountModel>> customerAccount(
    @Path('id') int id,
  );
}
