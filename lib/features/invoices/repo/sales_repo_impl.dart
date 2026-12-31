import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_scan_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/invoices/web_services/sales_web_services.dart';

/// Every Laravel invoices interface over [SalesWebServices]. One instance
/// serves them all.
///
/// The server sends no price names on lines, and a null `category_key`
/// when the main category has no key, so an opened invoice gets both from
/// the products the device has cached ([_cachedProducts]); a key the server
/// sends always wins.
final class SalesRepoImpl
    implements SaleDraftRepo, InvoiceReader, ReturnsRepo, DebtsRepo {
  new(this._api, {this._cachedProducts});

  final SalesWebServices _api;
  final List<ProductModel> Function()? _cachedProducts;

  Future<ApiResult<InvoiceModel>> _invoice(
    Future<BaseResponse<InvoiceModel>> Function() call,
  ) async => switch (await apiCall(call)) {
    Success(:final data) => Success(_named(data)),
    final Failure<InvoiceModel> failure => failure,
  };

  InvoiceModel _named(InvoiceModel invoice) {
    final cached = _cachedProducts;
    if (cached == null || invoice.items.isEmpty) return invoice;
    final products = {for (final p in cached()) p.id: p};
    return invoice.withItems([
      for (final i in invoice.items)
        if (products[i.productId] case final p?) i.describedBy(p) else i,
    ]);
  }

  @override
  Future<ApiResult<InvoiceModel>> open(OpenDraftRequest request) =>
      _invoice(() => _api.openDraft(request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> draft(int id) => invoice(id);

  @override
  Future<ApiResult<InvoiceModel?>> openDraft(int sellerId) async {
    // The most the server sends at once: drafts live for 120 minutes, so one
    // seller never has more.
    final listed = await invoices(
      InvoicesQueryRequest(
        status: InvoiceStatus.draft,
        sellerId: sellerId,
        perPage: 100,
      ),
    );
    if (listed case Failure(:final error)) return Failure(error);
    final drafts = listed.dataOrNull!.items;
    final found =
        drafts.where((d) => !d.totals.adjusted.syp.isZero).firstOrNull ??
        drafts.firstOrNull;
    if (found == null) return const Success(null);
    // List rows have no lines.
    return switch (await draft(found.id)) {
      Success(:final data) => Success(data.isDraft ? data : null),
      // It ended in between.
      Failure(:final error) when error.type == ApiErrorType.notFound =>
        const Success(null),
      Failure(:final error) => Failure(error),
    };
  }

  @override
  Future<ApiResult<InvoiceModel>> addItem(int id, AddItemRequest request) =>
      _invoice(() => _api.addItem(id, request.toJson()));

  @override
  Future<ApiResult<SaleScanModel>> scan(int id, String barcode) async =>
      switch (await apiCall(() => _api.scan(id, barcode, 1))) {
        Success(:final data) => Success(data.withInvoice(_named(data.invoice))),
        final Failure<SaleScanModel> failure => failure,
      };

  @override
  Future<ApiResult<InvoiceModel>> confirmScan(
    int id,
    int scanId,
    ConfirmScanRequest request,
  ) => _invoice(() => _api.confirmScan(id, scanId, request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> changeQuantity(
    int id,
    int itemId,
    int quantity,
  ) => _invoice(
    () => _api.changeItem(id, itemId, QuantityRequest(quantity).toJson()),
  );

  @override
  Future<ApiResult<InvoiceModel>> changeLineTier(
    int id,
    int itemId,
    PriceTier tier, {
    int? productUnitId,
  }) => _invoice(
    () => _api.changeItem(
      id,
      itemId,
      LinePriceTierRequest(tier, productUnitId: productUnitId).toJson(),
    ),
  );

  @override
  Future<ApiResult<InvoiceModel>> changeLineUnit(
    int id,
    int itemId,
    int productUnitId,
  ) => _invoice(
    () => _api.changeItem(id, itemId, LineUnitRequest(productUnitId).toJson()),
  );

  @override
  Future<ApiResult<InvoiceModel>> removeItem(int id, int itemId) =>
      _invoice(() => _api.removeItem(id, itemId));

  @override
  Future<ApiResult<InvoiceModel>> update(int id, UpdateDraftRequest request) =>
      _invoice(() => _api.updateDraft(id, request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> editPrices(
    int id,
    EditPricesRequest request,
  ) => _invoice(() => _api.editPrices(id, request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> finalize(int id, FinalizeRequest request) =>
      _invoice(() => _api.finalize(id, request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> cancel(int id, {String? reason}) =>
      _invoice(() => _api.cancel(id, CancelDraftRequest(reason).toJson()));

  @override
  Future<ApiResult<PageData<InvoiceModel>>> invoices(
    InvoicesQueryRequest query,
  ) => apiCall(() => _api.invoices(query.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> invoice(int id) =>
      _invoice(() => _api.invoice(id));

  @override
  Future<ApiResult<InvoiceModel>> byNumber(String invoiceNumber) =>
      _invoice(() => _api.byNumber(Uri.encodeComponent(invoiceNumber.trim())));

  @override
  Future<ApiResult<ReturnTapModel>> returnItem(
    int invoiceId,
    int itemId, {
    int? quantity,
  }) async => switch (await apiCall(
    () => _api.returnItem(invoiceId, itemId, {'quantity': ?quantity}),
  )) {
    Success(:final data) => Success(
      ReturnTapModel(returned: data.returned, invoice: _named(data.invoice)),
    ),
    final Failure<ReturnTapModel> failure => failure,
  };

  @override
  Future<ApiResult<InvoiceModel>> reissue(
    int invoiceId,
    ReissueRequest request,
  ) => _invoice(() => _api.reissue(invoiceId, request.toJson()));

  @override
  Future<ApiResult<List<ReturnModel>>> returnsOf(int invoiceId) =>
      apiCall(() => _api.returnsOf(invoiceId));

  @override
  Future<ApiResult<PaymentModel>> pay(
    int invoiceId,
    PayInvoiceRequest request,
  ) => apiCall(() => _api.pay(invoiceId, request.toJson()));

  @override
  Future<ApiResult<InvoiceModel>> changePaymentStatus(
    int invoiceId,
    PaymentStatusRequest request,
  ) => _invoice(() => _api.paymentStatus(invoiceId, request.toJson()));

  @override
  Future<ApiResult<CustomerAccountModel>> account(CustomerId customer) =>
      apiCall(() => _api.customerAccount(customer.value));
}
