import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'credit_status_model.freezed.dart';

/// How much more debt a customer can take in one currency before the
/// credit-limit warning (never a block).
@freezed
abstract class CreditStatusModel with _$CreditStatusModel {
  const factory({
    /// Null when the customer has no limit in this currency. Negative when
    /// they are already over it.
    Money? headroom,

    /// The limit itself; only for users with `viewDebts`.
    Money? limit,
  }) = _CreditStatusModel;

  const new _();

  bool get hasLimit => headroom != null;
}
