import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a limit may be set in USD, SYP, both or neither', () {
    expect(CreditLimit.validate().valueOrNull, const CreditLimit());
    final both = CreditLimit.validate(
      usd: const Money.usdCents(50000),
      syp: const Money.syp(2000000),
    ).valueOrNull!;
    expect(both.usd, const Money.usdCents(50000));
    expect(both.syp, const Money.syp(2000000));
    expect(both.isUnlimited, isFalse);
    expect(const CreditLimit().isUnlimited, isTrue);
  });

  test('a limit cannot be negative or in the wrong currency', () {
    final negative =
        CreditLimit.validate(usd: const Money.usdCents(-1)).failureOrNull!
            as ValidationFailure;
    expect(negative.errorsFor(CreditLimit.usdField), [
      CreditLimitError.negative,
    ]);

    final swapped =
        CreditLimit.validate(
              usd: const Money.syp(10),
              syp: const Money.usdCents(10),
            ).failureOrNull!
            as ValidationFailure;
    expect(swapped.errorsFor(CreditLimit.usdField), [
      CreditLimitError.wrongCurrency,
    ]);
    expect(swapped.errorsFor(CreditLimit.sypField), [
      CreditLimitError.wrongCurrency,
    ]);
  });
}
