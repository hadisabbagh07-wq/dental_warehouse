import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'credit_limit.freezed.dart';

/// Error codes for [CreditLimit.validate]; the UI maps them to Arabic copy.
abstract final class CreditLimitError {
  static const negative = 'credit_limit_negative';
  static const wrongCurrency = 'credit_limit_wrong_currency';
}

/// How much a customer may owe, per currency. A missing currency has no
/// limit. Only users with `Permission.editCreditLimit` change it.
@freezed
abstract class CreditLimit with _$CreditLimit {
  const factory({Money? usd, Money? syp}) = _CreditLimit;

  const new _();

  static const usdField = 'credit_limit_usd_cents';
  static const sypField = 'credit_limit_syp';

  /// Checks each amount is in its own currency and not negative.
  static Validated<CreditLimit> validate({Money? usd, Money? syp}) {
    String? check(Money? m, Currency expected) => switch (m) {
      null => null,
      Money(:final currency) when currency != expected =>
        CreditLimitError.wrongCurrency,
      Money(isNegative: true) => CreditLimitError.negative,
      _ => null,
    };
    final errors = {
      if (check(usd, Currency.usd) case final e?) usdField: [e],
      if (check(syp, Currency.syp) case final e?) sypField: [e],
    };
    if (errors.isNotEmpty) return Invalid(errors);
    return Valid(CreditLimit(usd: usd, syp: syp));
  }

  bool get isUnlimited => usd == null && syp == null;
}
