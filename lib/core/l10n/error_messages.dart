import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/stock/stock_count.dart';
import 'package:dental_warehouse/core/logic/business/validation/credentials.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/purchase_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';

/// Arabic copy for errors. Server messages arrive in Arabic and are shown
/// as sent; local codes (for example [CredentialsError]) are translated.
extension ErrorMessages on AppLocalizations {
  String fieldError(String codeOrMessage) => switch (codeOrMessage) {
    CredentialsError.emailRequired => emailRequired,
    CredentialsError.emailInvalid => emailInvalid,
    CredentialsError.passwordRequired => passwordRequired,
    CredentialsError.passwordTooShort => passwordTooShort,
    CustomerDraftError.nameRequired => nameRequired,
    CustomerDraftError.phoneRequired => phoneRequired,
    CustomerDraftError.phoneInvalid => phoneInvalid,
    ProductDraftError.nameRequired => productNameRequired,
    ProductDraftError.categoryRequired => categoryRequired,
    ProductDraftError.priceRequired => priceRequired,
    ProductDraftError.countInvalid => countInvalid,
    UnitsDraftError.unitRequired => unitRequired,
    UnitsDraftError.unitRepeated => unitRepeated,
    UnitsDraftError.factorInvalid => unitFactorInvalid,
    UnitsDraftError.factorRepeated => unitFactorRepeated,
    UnitsDraftError.barcodeRepeated => unitBarcodeRepeated,
    StockCountError.negative => stockNegative,
    PurchaseDraftError.supplierRequired => purchaseSupplierRequired,
    PurchaseDraftError.itemsRequired => purchaseItemsRequired,
    PurchaseDraftError.quantityInvalid => purchaseQuantityInvalid,
    PurchaseDraftError.costRequired => purchaseUnitCostRequired,
    PurchaseDraftError.priceNotPositive => purchasePriceNotPositive,
    PhotoError.accessDenied => photoAccessDenied,
    PhotoError.failed => photoFailed,
    PhotoError.tooMany => photoTooMany,
    AmountError.invalid => amountInvalid,
    AmountError.tooManyDecimals => amountTooManyDecimals,
    _ => codeOrMessage,
  };

  /// By [ApiError.type], never by comparing message strings.
  String errorMessage(ApiError error) => switch (error) {
    ApiError(code: ApiCodes.dashboardOnly) => dashboardOnlyAccount,
    ApiError(code: ApiCodes.accountDisabled) => accountDisabled,
    ApiError(code: ApiCodes.soldOut) => soldOut,
    ApiError(code: ApiCodes.invoiceEditForbidden) => invoiceEditForbidden,
    ApiError(type: ApiErrorType.network) => noConnectionTryAgain,
    ApiError(type: ApiErrorType.timeout || ApiErrorType.server) => serverError,
    ApiError(
      type: ApiErrorType.validation ||
          ApiErrorType.conflict ||
          ApiErrorType.permission ||
          ApiErrorType.notFound ||
          ApiErrorType.rateLimited ||
          ApiErrorType.unauthorized,
      :final message?,
    ) =>
      message,
    _ => unexpectedError,
  };
}
