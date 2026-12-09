import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/business/pricing/product_prices.dart';
import 'package:flutter_test/flutter_test.dart';

final _rate = ExchangeRate(13000);

/// Composite A2: retail $45.00, student $40.00, cost $32.00.
final ProductPrices _withCost = ProductPrices.validate(
  retail: const Money.usdCents(4500),
  student: const Money.usdCents(4000),
  wholesale: const Money.usdCents(3200),
)!;
final ProductPrices _noCost = _withCost.withoutWholesale();

/// Bond: retail $12.35 (160,550 SYP), student $11.99 (155,870 SYP).
final ProductPrices _bond = ProductPrices.validate(
  retail: const Money.usdCents(1235),
  student: const Money.usdCents(1199),
)!;

InvoiceLine _line({
  int productId = 1,
  ProductPrices? prices,
  int quantity = 1,
  int stock = 40,
  Money? override,
}) => InvoiceLine(
  productId: productId,
  prices: prices ?? _noCost,
  quantity: quantity,
  stockAvailable: stock,
  priceOverride: override,
);

InvoiceCalculator _calc({
  Currency currency = Currency.syp,
  PriceTier tier = PriceTier.retail,
  Set<Permission> permissions = const {},
}) => InvoiceCalculator(
  currency: currency,
  tier: tier,
  rate: _rate,
  permissions: permissions,
);

void main() {
  group('line price', () {
    test('SYP: the tier price converted per unit, then times quantity', () {
      final line = _calc().price(_line(prices: _bond, quantity: 3));
      expect(line.basePrice, const Money.syp(160550));
      expect(line.unitPrice, const Money.syp(160550));
      expect(line.total, const Money.syp(481650));
      expect(line.overridden, isFalse);
      expect(line.issues, isEmpty);
    });

    test('USD: the tier price as is', () {
      final line = _calc(
        currency: Currency.usd,
        tier: PriceTier.student,
      ).price(_line(prices: _bond, quantity: 2));
      expect(line.unitPrice, const Money.usdCents(1199));
      expect(line.total, const Money.usdCents(2398));
    });

    test('the student tier uses the student price', () {
      final line = _calc(tier: PriceTier.student).price(_line());
      expect(line.unitPrice, const Money.syp(520000));
    });

    test('wholesale is not a selling tier', () {
      expect(() => _calc(tier: PriceTier.wholesale), throwsArgumentError);
    });
  });

  group('override', () {
    test('replaces the unit price and keeps the original', () {
      final line = _calc().price(
        _line(quantity: 2, override: const Money.syp(550000)),
      );
      expect(line.unitPrice, const Money.syp(550000));
      expect(line.basePrice, const Money.syp(585000));
      expect(line.total, const Money.syp(1100000));
      expect(line.overridden, isTrue);
    });

    test('an override equal to the base price is not flagged', () {
      final line = _calc().price(_line(override: const Money.syp(585000)));
      expect(line.overridden, isFalse);
    });

    test('a negative override is an issue', () {
      final line = _calc().price(_line(override: const Money.syp(-1)));
      expect(line.issues, contains(LineIssue.negativePrice));
    });

    test('an override in the other currency is a programmer error', () {
      expect(
        () => _calc().price(_line(override: const Money.usdCents(100))),
        throwsArgumentError,
      );
    });

    test('never changes the product base prices', () {
      final input = _line(prices: _withCost, override: const Money.syp(1));
      _calc(permissions: {Permission.sellBelowCost}).price(input);
      expect(input.prices, _withCost);
    });
  });

  group('below cost', () {
    // Cost $32.00 = 416,000 SYP.
    test('blocked without sellBelowCost when the cost is known', () {
      final line = _calc().price(
        _line(prices: _withCost, override: const Money.syp(415999)),
      );
      expect(line.issues, {LineIssue.belowCost});
    });

    test('exactly the cost is allowed', () {
      final line = _calc().price(
        _line(prices: _withCost, override: const Money.syp(416000)),
      );
      expect(line.issues, isEmpty);
    });

    test('allowed with sellBelowCost', () {
      final line = _calc(permissions: {Permission.sellBelowCost})
          .price(_line(prices: _withCost, override: const Money.syp(1000)));
      expect(line.issues, isEmpty);
    });

    test('USD invoices compare in cents', () {
      final line = _calc(
        currency: Currency.usd,
      ).price(_line(prices: _withCost, override: const Money.usdCents(3199)));
      expect(line.issues, {LineIssue.belowCost});
    });

    test('unknown cost (a Worker): left to the server', () {
      final line = _calc().price(_line(override: const Money.syp(1)));
      expect(line.issues, isEmpty);
    });
  });

  group('quantity', () {
    test('at most the stock seen', () {
      expect(_calc().price(_line(quantity: 40)).issues, isEmpty);
      expect(_calc().price(_line(quantity: 41)).issues, {
        LineIssue.exceedsStock,
      });
    });

    test('at least one', () {
      expect(_calc().price(_line(quantity: 0)).issues, {
        LineIssue.quantityBelowOne,
      });
    });

    test('out of stock: nothing can be sold', () {
      expect(_calc().price(_line(stock: 0)).issues, {LineIssue.exceedsStock});
    });
  });

  group('totals', () {
    test('sum of lines in the invoice currency, with the USD equivalent', () {
      final totals = _calc().totals([
        _line(quantity: 2), // 1,170,000
        _line(productId: 2, prices: _bond), // 160,550
      ]);
      expect(totals.total, const Money.syp(1330550));
      // 1,330,550 / 13,000 = 102.3500 -> $102.35
      expect(totals.equivalent, const Money.usdCents(10235));
      expect(totals.isValid, isTrue);
    });

    test('a USD invoice shows the SYP equivalent', () {
      final totals = _calc(currency: Currency.usd)
          .totals([_line(prices: _bond, quantity: 3)]);
      expect(totals.total, const Money.usdCents(3705));
      expect(totals.equivalent, const Money.syp(481650));
    });

    test('the same lines in SYP and USD agree through the rate', () {
      final lines = [_line(quantity: 3), _line(productId: 2, prices: _bond)];
      final syp = _calc().totals(lines);
      final usd = _calc(currency: Currency.usd).totals(lines);
      expect(syp.total, usd.equivalent);
    });

    test('empty or with an issue: not valid to save', () {
      expect(_calc().totals(const []).isValid, isFalse);
      expect(_calc().totals(const []).total, const Money.syp(0));
      expect(_calc().totals([_line(quantity: 99)]).isValid, isFalse);
    });
  });

  group('value equality (states compare figures)', () {
    test('same inputs give equal lines and totals', () {
      final a = _calc().totals([_line(quantity: 2), _line(productId: 2)]);
      final b = _calc().totals([_line(quantity: 2), _line(productId: 2)]);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.lines.first, b.lines.first);
      expect(a.lines.first.hashCode, b.lines.first.hashCode);
      expect(_line(), _line());
      expect(_line().hashCode, _line().hashCode);
    });

    test('any difference makes them unequal', () {
      final base = _calc().totals([_line(quantity: 2)]);
      expect(base, isNot(_calc().totals([_line(quantity: 3)])));
      expect(base, isNot(_calc().totals([_line(quantity: 2), _line()])));
      expect(base, isNot(_calc().totals([_line(quantity: 2, prices: _bond)])));
      expect(_line(), isNot(_line(stock: 3)));
      expect(_line(), isNot(_line(override: const Money.syp(1))));
      expect(_line(), isNot(_line(productId: 2)));
      expect(
        _calc().price(_line(quantity: 50)),
        isNot(_calc().price(_line(quantity: 50, stock: 60))),
        reason: 'issues differ',
      );
    });
  });
}
