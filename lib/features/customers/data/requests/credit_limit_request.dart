import 'package:dental_warehouse/core/logic/business/customers/credit_limit.dart';
import 'package:json_annotation/json_annotation.dart';

part 'credit_limit_request.g.dart';

/// Body of `PATCH /customers/{id}/credit-limit`. `null` removes the limit
/// in that currency, so nulls are always sent.
@JsonSerializable(createFactory: false, includeIfNull: true)
final class CreditLimitRequest {
  new({this.usdCents, this.syp});

  factory fromCreditLimit(CreditLimit limit) => CreditLimitRequest(
    usdCents: limit.usd?.minorUnits,
    syp: limit.syp?.minorUnits,
  );

  @JsonKey(name: 'usd_cents')
  final int? usdCents;
  final int? syp;

  Map<String, Object?> toJson() => _$CreditLimitRequestToJson(this);
}
