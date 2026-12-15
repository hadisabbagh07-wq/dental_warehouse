/// Currencies the warehouse trades in.
///
/// Amounts are stored as whole minor units: USD in cents, SYP in whole lira
/// (the Syrian pound has no subunit in practice).
enum Currency {
  usd(code: 'USD', minorUnitsPerMajor: 100),
  syp(code: 'SYP', minorUnitsPerMajor: 1);

  new({required this.code, required this.minorUnitsPerMajor});

  /// ISO 4217 code.
  final String code;

  /// How many minor units make one major unit.
  final int minorUnitsPerMajor;

  /// The other currency of a `MoneyPair` (the "≈" equivalent).
  Currency get other => this == usd ? syp : usd;
}
