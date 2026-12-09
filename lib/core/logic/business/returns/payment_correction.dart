import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:meta/meta.dart';

/// A saved invoice as the Admin's payment-type correction sees it.
@immutable
final class CorrectableInvoice {
  const new({
    required this.total,
    required this.current,
    required this.hasCustomer,
    required this.hasReturns,
  });

  final Money total;

  /// How it was paid: [PaymentSettled.paid] and its debt.
  final PaymentSettled current;
  final bool hasCustomer;
  final bool hasReturns;
}

/// Why a correction cannot be saved.
enum CorrectionIssue {
  reasonRequired,

  /// Saleh's rule: no correction once an invoice has returns.
  hasReturns,

  /// The new payment is the one already recorded.
  unchanged,
}

@immutable
sealed class CorrectionResult {
  const new();
}

/// The before / after shown in the confirm dialog.
final class CorrectionAccepted extends CorrectionResult {
  const new({required this.before, required this.after, required this.reason});

  final PaymentSettled before;
  final PaymentSettled after;
  final String reason;

  /// Added to (positive) or taken from (negative) the customer's debt.
  Money get debtChange => after.debtAdded - before.debtAdded;

  @override
  bool operator ==(Object other) =>
      other is CorrectionAccepted &&
      other.before == before &&
      other.after == after &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(before, after, reason);
}

final class CorrectionRejected extends CorrectionResult {
  const new({this.issues = const {}, this.payment = const {}});

  final Set<CorrectionIssue> issues;

  /// The new payment itself is invalid (customer, paid bounds).
  final Set<PaymentIssue> payment;

  @override
  bool operator ==(Object other) =>
      other is CorrectionRejected &&
      other.issues.length == issues.length &&
      other.issues.containsAll(issues) &&
      other.payment.length == payment.length &&
      other.payment.containsAll(payment);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(issues),
    Object.hashAllUnordered(payment),
  );

  @override
  String toString() => 'CorrectionRejected($issues, $payment)';
}

/// The Admin-only payment-type correction (plan 4b). The invoice is never
/// edited: the server keeps the correction as its own audited record.
abstract final class PaymentCorrection {
  static CorrectionResult apply(
    CorrectableInvoice invoice,
    PaymentPlan plan, {
    required String reason,
  }) {
    final trimmed = reason.trim();
    final issues = {
      if (trimmed.isEmpty) CorrectionIssue.reasonRequired,
      if (invoice.hasReturns) CorrectionIssue.hasReturns,
    };
    final settled = settlePayment(
      plan,
      total: invoice.total,
      hasCustomer: invoice.hasCustomer,
    );
    final payment = switch (settled) {
      PaymentRejected(:final issues) => issues,
      PaymentSettled() => const <PaymentIssue>{},
    };
    if (settled is PaymentSettled && settled == invoice.current) {
      issues.add(CorrectionIssue.unchanged);
    }
    if (issues.isNotEmpty || payment.isNotEmpty) {
      return CorrectionRejected(
        issues: Set.unmodifiable(issues),
        payment: payment,
      );
    }
    return CorrectionAccepted(
      before: invoice.current,
      after: settled as PaymentSettled,
      reason: trimmed,
    );
  }
}
