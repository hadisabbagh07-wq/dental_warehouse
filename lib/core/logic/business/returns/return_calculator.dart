import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:meta/meta.dart';

/// One line of a saved invoice, as a return sees it: the price it was
/// sold at (overridden or not) and how many are already back.
@immutable
final class ReturnableLine {
  const new({
    required this.lineId,
    required this.unitPrice,
    required this.sold,
    this.returned = 0,
  });

  final int lineId;

  /// The snapshot price on the invoice, never today's catalog price.
  final Money unitPrice;
  final int sold;

  /// Across every earlier return on the invoice.
  final int returned;

  int get returnable => sold - returned;

  ReturnableLine withReturned(int more) => ReturnableLine(
    lineId: lineId,
    unitPrice: unitPrice,
    sold: sold,
    returned: returned + more,
  );

  @override
  bool operator ==(Object other) =>
      other is ReturnableLine &&
      other.lineId == lineId &&
      other.unitPrice == unitPrice &&
      other.sold == sold &&
      other.returned == returned;

  @override
  int get hashCode => Object.hash(lineId, unitPrice, sold, returned);
}

/// Whether an invoice has had returns (the list's status chips).
enum ReturnStatus { none, partial, full }

/// A saved invoice as returns see it: its currency and rate snapshot, its
/// lines and what it still owes.
@immutable
final class ReturnableInvoice {
  const new({
    required this.currency,
    required this.rate,
    required this.lines,
    required this.remainingDebt,
  });

  final Currency currency;

  /// The invoice's rate: "≈" amounts use it, not today's.
  final ExchangeRate rate;
  final List<ReturnableLine> lines;

  /// What this invoice still adds to the customer's debt, in [currency].
  final Money remainingDebt;

  ReturnStatus get status {
    final returned = lines.fold(0, (n, l) => n + l.returned);
    if (returned == 0) return ReturnStatus.none;
    return lines.every((l) => l.returnable == 0)
        ? ReturnStatus.full
        : ReturnStatus.partial;
  }

  /// The invoice after [settled]: more returned, less debt. Each later
  /// return starts from this.
  ReturnableInvoice after(ReturnSettled settled) => ReturnableInvoice(
    currency: currency,
    rate: rate,
    remainingDebt: remainingDebt - settled.debtReduction,
    lines: [
      for (final l in lines) l.withReturned(settled.quantities[l.lineId] ?? 0),
    ],
  );
}

/// One picked line: `quantity` of `lineId` back.
typedef ReturnPick = ({int lineId, int quantity});

/// Why a pick cannot be returned; the UI maps each to Arabic copy.
enum ReturnIssue {
  /// More than sold minus already returned.
  overReturn,
  quantityBelowOne,

  /// The line is not on this invoice.
  unknownLine,
}

@immutable
sealed class ReturnResult {
  const new();
}

/// The figures shown before "تأكيد الإرجاع" and sent with the return.
final class ReturnSettled extends ReturnResult {
  const new({
    required this.quantities,
    required this.amount,
    required this.equivalent,
    required this.debtReduction,
    required this.cashRefund,
  });

  /// Line id → quantity returned.
  final Map<int, int> quantities;

  /// Σ quantity × the sold price, in the invoice currency.
  final Money amount;

  /// [amount] in the other currency at the invoice's rate ("≈").
  final Money equivalent;

  /// "يُخصم من دين الفاتورة": first, up to the invoice's remaining debt.
  final Money debtReduction;

  /// "يُعاد نقداً للزبون": the rest.
  final Money cashRefund;

  @override
  bool operator ==(Object other) =>
      other is ReturnSettled &&
      other.amount == amount &&
      other.equivalent == equivalent &&
      other.debtReduction == debtReduction &&
      other.cashRefund == cashRefund &&
      other.quantities.length == quantities.length &&
      other.quantities.entries.every((e) => quantities[e.key] == e.value);

  @override
  int get hashCode => Object.hash(amount, debtReduction, cashRefund);

  @override
  String toString() =>
      'ReturnSettled(amount: $amount, debt: $debtReduction, '
      'refund: $cashRefund)';
}

final class ReturnRejected extends ReturnResult {
  const new({this.lines = const {}, this.nothingPicked = false});

  /// Line id → why it cannot be returned.
  final Map<int, ReturnIssue> lines;

  /// No quantity was picked at all.
  final bool nothingPicked;

  @override
  bool operator ==(Object other) =>
      other is ReturnRejected &&
      other.nothingPicked == nothingPicked &&
      other.lines.length == lines.length &&
      other.lines.entries.every((e) => lines[e.key] == e.value);

  @override
  int get hashCode => Object.hash(nothingPicked, lines.length);

  @override
  String toString() => 'ReturnRejected($lines, nothing: $nothingPicked)';
}

/// The money of a return (plan 4b): from the original invoice's snapshot
/// only, settled against that invoice's debt first, then as cash.
abstract final class ReturnCalculator {
  static ReturnResult settle(
    ReturnableInvoice invoice,
    Iterable<ReturnPick> picks,
  ) {
    final byId = {for (final l in invoice.lines) l.lineId: l};
    final quantities = <int, int>{};
    for (final p in picks) {
      quantities[p.lineId] = (quantities[p.lineId] ?? 0) + p.quantity;
    }
    final issues = <int, ReturnIssue>{};
    for (final MapEntry(key: id, value: q) in quantities.entries) {
      final line = byId[id];
      if (line == null) {
        issues[id] = ReturnIssue.unknownLine;
      } else if (q < 1) {
        issues[id] = ReturnIssue.quantityBelowOne;
      } else if (q > line.returnable) {
        issues[id] = ReturnIssue.overReturn;
      }
    }
    if (issues.isNotEmpty) return ReturnRejected(lines: issues);
    if (quantities.isEmpty) return const ReturnRejected(nothingPicked: true);

    final amount = Money.sum(invoice.currency, [
      for (final MapEntry(key: id, value: q) in quantities.entries)
        byId[id]!.unitPrice.times(q),
    ]);
    final owed = invoice.remainingDebt.isNegative
        ? Money.zero(invoice.currency)
        : invoice.remainingDebt;
    final debtReduction = amount < owed ? amount : owed;
    final other = invoice.currency == Currency.syp
        ? Currency.usd
        : Currency.syp;
    return ReturnSettled(
      quantities: Map.unmodifiable(quantities),
      amount: amount,
      equivalent: invoice.rate.convert(amount, other),
      debtReduction: debtReduction,
      cashRefund: amount - debtReduction,
    );
  }
}
