import 'package:dental_warehouse/core/logic/business/money/money_value.dart';

/// Whether a return is paid off entirely by the invoice's debt, so there
/// is nothing left to settle as store credit or a refund (the server
/// reduces the debt first). Display only: the server still computes the
/// settlement. Both amounts are the server's USD values (debts are kept in
/// USD).
bool returnCoveredByDebt({
  required MoneyValue returnedUsd,
  required MoneyValue dueUsd,
}) => !dueUsd.isLessThan(returnedUsd);
