import 'package:dental_warehouse/core/logic/business/customers/credit_limit.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'credit_limit_response_model.freezed.dart';
part 'credit_limit_response_model.g.dart';

/// The `credit_limit` object; the server sends it only to users with
/// `view_debts`. A `null` amount means no limit in that currency.
@freezed
abstract class CreditLimitResponseModel with _$CreditLimitResponseModel {
  const factory({@JsonKey(name: 'usd_cents') int? usdCents, int? syp}) =
      _CreditLimitResponseModel;

  const new _();

  factory fromJson(Map<String, Object?> json) =>
      _$CreditLimitResponseModelFromJson(json);

  factory fromCreditLimit(CreditLimit limit) => CreditLimitResponseModel(
    usdCents: limit.usd?.minorUnits,
    syp: limit.syp?.minorUnits,
  );

  /// Throws [InvalidDataException] for a negative amount.
  CreditLimit toCreditLimit() {
    if ((usdCents ?? 0) < 0 || (syp ?? 0) < 0) {
      throw const InvalidDataException('negative credit limit');
    }
    return CreditLimit(
      usd: usdCents == null ? null : Money.usdCents(usdCents!),
      syp: syp == null ? null : Money.syp(syp!),
    );
  }
}
