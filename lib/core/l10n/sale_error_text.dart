import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_state.dart';

/// The copy for a sale change or finalize the server refused. A worker's
/// `403` names the action (CLAUDE.md §1); known codes have their own copy;
/// anything else shows the server's message.
String saleErrorText(
  AppLocalizations l10n,
  ApiError error, {
  SaleAction? action,
}) => switch ((action, error)) {
  (SaleAction.price, ApiError(type: ApiErrorType.permission)) =>
    l10n.salePriceForbidden,
  (SaleAction.cancel, ApiError(type: ApiErrorType.permission)) =>
    l10n.saleCancelForbidden,
  (_, ApiError(code: ApiCodes.insufficientStock)) => l10n.lineNowOutOfStock,
  (_, ApiError(code: ApiCodes.belowCost)) => l10n.lineBelowCost,
  (_, ApiError(code: ApiCodes.customerRequired)) =>
    l10n.customerRequiredForDebt,
  (_, ApiError(code: ApiCodes.draftNotFound, message: null)) =>
    l10n.saleDraftGone,
  _ => l10n.errorMessage(error),
};
