import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/invoices/web_services/sales_web_services.dart';

/// Every Laravel invoices interface over [SalesWebServices]. One instance
/// serves them all.
final class SalesRepoImpl
    implements
        SaleDraftRepo,
        InvoiceReader,
        ReturnsRepo,
        DebtsRepo,
        PaymentStatusRepo {
  new(this._api);

  final SalesWebServices _api;

  @override
  Future<ApiResult<InvoiceModel>> open(OpenDraftRequest request) =>
      apiCall(() => _api.openDraft(request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> draft(int id) => invoice(id);

  @override
  Future<ApiResult<InvoiceModel>> addItem(int id, AddItemRequest request) =>
      apiCall(() => _api.addItem(id, request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> changeQuantity(
    int id,
    int itemId,
    int quantity,
  ) => apiCall(
    () => _api.changeItem(id, itemId, QuantityRequest(quantity).toJson()),
  );

  @override
  Future<ApiResult<InvoiceModel>> changeLineTier(
    int id,
    int itemId,
    PriceTier tier,
  ) => apiCall(
    () => _api.changeItem(id, itemId, LinePriceTierRequest(tier).toJson()),
  );

  @override
  Future<ApiResult<InvoiceModel>> removeItem(int id, int itemId) =>
      apiCall(() => _api.removeItem(id, itemId));

  @override
  Future<ApiResult<InvoiceModel>> update(int id, UpdateDraftRequest request) =>
      apiCall(() => _api.updateDraft(id, request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> editPrices(
    int id,
    EditPricesRequest request,
  ) => apiCall(() => _api.editPrices(id, request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> finalize(int id, FinalizeRequest request) =>
      apiCall(() => _api.finalize(id, request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> cancel(int id) =>
      apiCall(() => _api.cancel(id));

  @override
  Future<ApiResult<PageData<InvoiceModel>>> invoices(
    InvoicesQueryRequest query,
  ) => apiCall(() => _api.invoices(query.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> invoice(int id) =>
      apiCall(() => _api.invoice(id));

  @override
  Future<ApiResult<InvoiceModel>> byNumber(String invoiceNumber) =>
      apiCall(() => _api.byNumber(Uri.encodeComponent(invoiceNumber.trim())));

  @override
  Future<ApiResult<ReturnTapModel>> returnItem(
    int invoiceId,
    int itemId, {
    int? quantity,
  }) => apiCall(
    () => _api.returnItem(invoiceId, itemId, {'quantity': ?quantity}),
  );

  @override
  Future<ApiResult<InvoiceModel>> reissue(
    int invoiceId,
    ReissueRequest request,
  ) => apiCall(() => _api.reissue(invoiceId, request.toJson()));

  @override
  Future<ApiResult<List<ReturnModel>>> returnsOf(int invoiceId) =>
      apiCall(() => _api.returnsOf(invoiceId));

  @override
  Future<ApiResult<PaymentModel>> pay(
    int invoiceId,
    PayInvoiceRequest request,
  ) => apiCall(() => _api.pay(invoiceId, request.toJson()));

  @override
  Future<ApiResult<CustomerAccountModel>> account(CustomerId customer) =>
      apiCall(() => _api.customerAccount(customer.value));

  @override
  Future<ApiResult<InvoiceModel>> changePaymentStatus(
    int invoiceId,
    PaymentStatusRequest request,
  ) => apiCall(() => _api.changePaymentStatus(invoiceId, request.toJson()));
}
