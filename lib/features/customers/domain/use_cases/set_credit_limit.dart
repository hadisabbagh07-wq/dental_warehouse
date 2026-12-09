import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_repository.dart';

/// Validates and saves a customer's credit limit (Admin).
final class SetCreditLimit {
  const new(this._writer);

  final CreditLimitWriter _writer;

  Future<Result<Customer>> call(CustomerId id, {Money? usd, Money? syp}) {
    return switch (CreditLimit.validate(usd: usd, syp: syp)) {
      Success(:final value) => _writer.setCreditLimit(id, value),
      Err(:final failure) => Future.syncValue(Err(failure)),
    };
  }
}
