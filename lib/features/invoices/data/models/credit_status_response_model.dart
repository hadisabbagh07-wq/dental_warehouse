import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_response_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'credit_status_response_model.freezed.dart';
part 'credit_status_response_model.g.dart';

/// Response of `GET /customers/{id}/credit-status?currency=`. Amounts are
/// minor units of `currency`; `limit_minor` is left out without
/// `view_debts`.
@freezed
abstract class CreditStatusResponseModel with _$CreditStatusResponseModel {
  const factory({
    required String currency,
    @JsonKey(name: 'has_limit') required bool hasLimit,
    @JsonKey(name: 'headroom_minor') int? headroomMinor,
    @JsonKey(name: 'limit_minor', includeIfNull: false) int? limitMinor,
  }) = _CreditStatusResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$CreditStatusResponseModelFromJson(json);

  factory fromStatus(CreditStatusModel s, Currency currency) =>
      CreditStatusResponseModel(
        currency: currency.code,
        hasLimit: s.hasLimit,
        headroomMinor: s.headroom?.minorUnits,
        limitMinor: s.limit?.minorUnits,
      );

  /// Throws [InvalidDataException] when the answer is for another
  /// currency, a limit has no headroom, or the limit is negative.
  CreditStatusModel toStatus(Currency asked) {
    if (currencyFromCode(currency) != asked) {
      throw const InvalidDataException('credit status in another currency');
    }
    if (!hasLimit) return const CreditStatusModel();
    if (headroomMinor == null || (limitMinor ?? 0) < 0) {
      throw const InvalidDataException('credit status without headroom');
    }
    return CreditStatusModel(
      headroom: Money(headroomMinor!, asked),
      limit: limitMinor == null ? null : Money(limitMinor!, asked),
    );
  }
}
