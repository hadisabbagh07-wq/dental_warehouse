import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_invoice_request.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/web_services/invoices_web_services.dart';

/// [InvoiceCreator] and [CustomerCreditRepo] over the Laravel endpoints in
/// docs/api_contract.md.
final class InvoicesRepoImpl implements InvoiceCreator, CustomerCreditRepo {
  new(this._api);

  final InvoicesWebServices _api;

  @override
  Future<ApiResult<SaleInvoiceModel>> createSale(
    NewSaleModel sale, {
    required String idempotencyKey,
  }) => ErrorHandler.guard(
    () async => (await _api.createSale(
      idempotencyKey,
      SaleInvoiceRequest.fromSale(sale),
    )).data.toInvoice(),
  );

  @override
  Future<ApiResult<CreditStatusModel>> creditStatus(
    CustomerId id,
    Currency currency,
  ) => ErrorHandler.guard(
    () async =>
        (await _api.creditStatus(id.value, currency.code)).toStatus(currency),
  );
}
