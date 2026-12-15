import 'package:dental_warehouse/core/logic/business/invoice/return_settlement.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:flutter_test/flutter_test.dart';

MoneyValue _usd(int units) => MoneyValue(units, Currency.usd);

void main() {
  test('covered when the debt is at least the return', () {
    expect(
      returnCoveredByDebt(returnedUsd: _usd(450000), dueUsd: _usd(1350000)),
      isTrue,
    );
    expect(
      returnCoveredByDebt(returnedUsd: _usd(450000), dueUsd: _usd(450000)),
      isTrue,
    );
  });

  test('not covered when the return is more than the debt, or no debt', () {
    expect(
      returnCoveredByDebt(returnedUsd: _usd(1800000), dueUsd: _usd(1350000)),
      isFalse,
    );
    expect(
      returnCoveredByDebt(returnedUsd: _usd(450000), dueUsd: _usd(0)),
      isFalse,
    );
  });

  test('a different currency is a programming error', () {
    expect(
      () => returnCoveredByDebt(
        returnedUsd: _usd(1),
        dueUsd: const MoneyValue(1, Currency.syp),
      ),
      throwsArgumentError,
    );
  });
}
