import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:meta/meta.dart';

/// The three payment types, as saved on an invoice.
enum PaymentType { cash, credit, partial }

/// How a sale is paid (CLAUDE.md section 1). Amounts are in the invoice
/// currency; debt is recorded in that currency.
@immutable
sealed class PaymentPlan {
  const new();

  /// نقدي: fully paid; the customer is optional ("زبون نقدي").
  const factory cash() = CashPayment;

  /// دين: nothing paid; the whole total is added to the customer's debt.
  const factory credit() = CreditPayment;

  /// جزئي: [paid] now; the remainder is added to the customer's debt.
  const factory partial(Money paid) = PartialPayment;

  PaymentType get type => switch (this) {
    CashPayment() => PaymentType.cash,
    CreditPayment() => PaymentType.credit,
    PartialPayment() => PaymentType.partial,
  };
}

final class CashPayment extends PaymentPlan {
  const new();

  @override
  bool operator ==(Object other) => other is CashPayment;

  @override
  int get hashCode => (CashPayment).hashCode;
}

final class CreditPayment extends PaymentPlan {
  const new();

  @override
  bool operator ==(Object other) => other is CreditPayment;

  @override
  int get hashCode => (CreditPayment).hashCode;
}

final class PartialPayment extends PaymentPlan {
  const new(this.paid);

  final Money paid;

  @override
  bool operator ==(Object other) =>
      other is PartialPayment && other.paid == paid;

  @override
  int get hashCode => Object.hash(PartialPayment, paid);
}

/// Why a payment choice cannot be saved; the UI maps each to Arabic copy.
enum PaymentIssue {
  /// Credit and partial need a customer to carry the debt.
  customerRequired,
  paidNotPositive,

  /// Paying the whole total is a cash sale.
  paidNotBelowTotal,
}

@immutable
sealed class PaymentResult {
  const new();
}

/// What is paid now and what is added to the customer's debt.
final class PaymentSettled extends PaymentResult {
  const new({required this.paid, required this.debtAdded});

  final Money paid;
  final Money debtAdded;

  @override
  bool operator ==(Object other) =>
      other is PaymentSettled &&
      other.paid == paid &&
      other.debtAdded == debtAdded;

  @override
  int get hashCode => Object.hash(paid, debtAdded);

  @override
  String toString() => 'PaymentSettled(paid: $paid, debtAdded: $debtAdded)';
}

final class PaymentRejected extends PaymentResult {
  const new(this.issues);

  /// Every issue at once, so the sheet can show them together.
  final Set<PaymentIssue> issues;

  @override
  bool operator ==(Object other) =>
      other is PaymentRejected &&
      other.issues.length == issues.length &&
      other.issues.containsAll(issues);

  @override
  int get hashCode => Object.hashAllUnordered(issues);

  @override
  String toString() => 'PaymentRejected($issues)';
}

/// Splits [total] into paid and debt for [plan].
PaymentResult settlePayment(
  PaymentPlan plan, {
  required Money total,
  required bool hasCustomer,
}) {
  final zero = Money.zero(total.currency);
  switch (plan) {
    case CashPayment():
      return PaymentSettled(paid: total, debtAdded: zero);
    case CreditPayment():
      return hasCustomer
          ? PaymentSettled(paid: zero, debtAdded: total)
          : const PaymentRejected({PaymentIssue.customerRequired});
    case PartialPayment(:final paid):
      if (paid.currency != total.currency) {
        throw ArgumentError(
          'Paid in ${paid.currency.code} on a ${total.currency.code} invoice.',
        );
      }
      final issues = {
        if (!hasCustomer) PaymentIssue.customerRequired,
        if (!paid.isPositive) PaymentIssue.paidNotPositive,
        if (paid >= total) PaymentIssue.paidNotBelowTotal,
      };
      return issues.isEmpty
          ? PaymentSettled(paid: paid, debtAdded: total - paid)
          : PaymentRejected(Set.unmodifiable(issues));
  }
}

/// The credit-limit warning (never a block): true when [debtAdded] is more
/// than the customer's remaining credit. [headroom] is null when the
/// customer has no limit; it is negative when they are already over it.
bool exceedsCredit({required Money debtAdded, required Money? headroom}) =>
    headroom != null && debtAdded.isPositive && debtAdded > headroom;
