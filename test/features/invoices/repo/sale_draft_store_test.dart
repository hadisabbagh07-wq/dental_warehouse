import 'dart:convert';
import 'dart:io';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_store.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';

void main() {
  late Directory dir;
  late CachingServices cache;
  late SaleDraftStore store;
  const worker = UserId(12);
  const admin = UserId(1);

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('draft_test');
    cache = await CachingServices.open(directory: dir.path, boxName: 'test');
    store = SaleDraftStore(cache);
  });

  tearDown(() async {
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  final withCost = ProductPrices.validate(
    retail: const Money.usdCents(4500),
    student: const Money.usdCents(4000),
    wholesale: const Money.usdCents(3200),
  )!;

  SaleDraftModel draft({ProductPrices? prices}) => SaleDraftModel(
    idempotencyKey: '0b9e5c1a-6f0d-4c1e-9a55-2f4a8d3b7c61',
    currency: Currency.syp,
    tier: PriceTier.retail,
    rate: ExchangeRate(13000),
    startedAt: DateTime.utc(2026, 12, 9, 9, 30),
    customer: const InvoiceCustomerModel(
      id: CustomerId(2),
      name: 'د. ليلى حداد',
    ),
    lines: [
      SaleDraftLineModel(
        productId: const ProductId(1),
        name: 'كومبوزيت ضوئي فيلتك Z350 XT لون A2',
        unit: 'محقنة',
        prices: prices ?? withCost.withoutWholesale(),
        quantity: 2,
        stockAvailable: 40,
        priceOverride: const Money.syp(560000),
      ),
      SaleDraftLineModel(
        productId: const ProductId(7),
        name: 'سنبلة ماسية',
        unit: 'قطعة',
        prices: withCost.withoutWholesale(),
        quantity: 1,
        stockAvailable: 3,
      ),
    ],
  );

  test('no draft at first', () {
    expect(store.read(worker), isNull);
  });

  test('a saved draft comes back the same', () async {
    await store.save(worker, draft());
    expect(store.read(worker), draft());
  });

  test('the cost price is never stored', () async {
    await store.save(admin, draft(prices: withCost));
    final raw = cache.getString(KKeys.saleDraftOf(admin.value))!;
    expect(raw, isNot(contains('wholesale')));
    expect(raw, isNot(contains('3200')));
    final restored = store.read(admin)!;
    expect(restored.lines.first.prices.wholesale, isNull);
    expect(restored.lines.first.prices.retail, const Money.usdCents(4500));
  });

  test('one draft per user; clear removes only that one', () async {
    await store.save(worker, draft());
    expect(store.read(admin), isNull);
    await store.save(admin, draft().copyWith(lines: const []));
    expect(store.read(worker)!.lines, hasLength(2));
    await store.clear(worker);
    expect(store.read(worker), isNull);
    expect(store.read(admin), isNotNull);
  });

  test('an empty draft keeps its key, rate and customer', () async {
    await store.save(worker, draft().copyWith(lines: const []));
    final restored = store.read(worker)!;
    expect(restored.lines, isEmpty);
    expect(restored.rate, ExchangeRate(13000));
    expect(restored.customer?.name, 'د. ليلى حداد');
    expect(restored.idempotencyKey, draft().idempotencyKey);
  });

  test('unreadable or outdated data means no draft, never a crash', () async {
    final key = KKeys.saleDraftOf(worker.value);
    await store.save(worker, draft());
    final good = jsonDecode(cache.getString(key)!) as Map<String, Object?>;
    final firstLine =
        (good['lines']! as List<Object?>).first! as Map<String, Object?>;
    for (final bad in <Object>[
      'not json',
      '[]',
      {...good, 'v': 2},
      {...good, 'currency': 'EUR'},
      {...good, 'price_tier': 'wholesale'},
      {...good, 'exchange_rate': 0},
      {...good, 'idempotency_key': ''},
      {...good, 'started_at': 'yesterday'},
      {
        ...good,
        'lines': [
          {...firstLine, 'retail_usd_cents': -1},
        ],
      },
    ]) {
      await cache.putString(key, bad is String ? bad : jsonEncode(bad));
      expect(store.read(worker), isNull, reason: '$bad');
    }
  });
}
