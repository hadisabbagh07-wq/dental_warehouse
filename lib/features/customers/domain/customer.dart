import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'customer.freezed.dart';

/// A customer's server id.
extension type const CustomerId(int value);

/// Who the customer is. Order is the order shown in pickers.
enum CustomerType { clinic, dentist, student, other }

/// Error codes for [CreditLimit.validate].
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
  static Result<CreditLimit> validate({Money? usd, Money? syp}) {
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
    if (errors.isNotEmpty) return Err(ValidationFailure(fieldErrors: errors));
    return Success(CreditLimit(usd: usd, syp: syp));
  }

  bool get isUnlimited => usd == null && syp == null;
}

/// A customer of the warehouse.
@freezed
abstract class Customer with _$Customer {
  const factory({
    required CustomerId id,
    required String name,
    required CustomerType type,
    required String phone,
    String? phone2,

    /// City and address, free text.
    String? address,

    /// Clinic name for clinics and dentists, university for students.
    String? organization,
    String? notes,

    /// `null` when the user may not see it (no `Permission.viewDebts`);
    /// the server leaves it out of the response for those users.
    CreditLimit? creditLimit,
  }) = _Customer;
}

/// One page of a customer list.
@freezed
abstract class CustomerPage with _$CustomerPage {
  const factory({
    required List<Customer> customers,
    required int page,
    required bool hasMore,
  }) = _CustomerPage;
}
