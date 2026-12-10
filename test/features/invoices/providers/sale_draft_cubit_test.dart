import 'dart:math';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/sale_app.dart' show ScriptedRateRepo;
import '../../../helpers/sale_drafts.dart';

const _user = UserId(1);
final Set<Permission> _worker = defaultPermissionsFor(Role.worker);
final _start = DateTime.utc(2026, 12, 9, 9, 30);

void main() {
  late SaleDraftStore store;
  late ScriptedRateRepo rate;

  setUp(() {
    store = SaleDraftStore(FakeCachingServices());
    rate = ScriptedRateRepo();
  });

  SaleDraftCubit build({Set<Permission>? permissions}) => SaleDraftCubit(
    store,
    rate,
    user: _user,
    permissions: permissions ?? _worker,
    random: Random(1),
    clock: () => _start,
  );

  SaleDraftReady ready(
    SaleDraftModel draft, {
    Set<Permission>? permissions,
    bool restored = false,
    bool rateFromCache = false,
  }) => SaleDraftReady(
    draft: draft,
    totals: InvoiceCalculator(
      currency: draft.currency,
      tier: draft.tier,
      rate: draft.rate,
      permissions: permissions ?? _worker,
    ).totals([for (final l in draft.lines) l.toInvoiceLine()]),
    restored: restored,
    rateFromCache: rateFromCache,
  );

  SaleDraftReady readyState(SaleDraftCubit c) => c.state as SaleDraftReady;

  group('start', () {
    blocTest<SaleDraftCubit, SaleDraftState>(
      'a fresh sale: SYP, retail, rate locked, a new key, nothing stored',
      build: build,
      act: (c) => c.start(),
      expect: () => [
        isA<SaleDraftReady>()
            .having((s) => s.draft.currency, 'currency', Currency.syp)
            .having((s) => s.draft.tier, 'tier', PriceTier.retail)
            .having((s) => s.draft.rate, 'rate', ExchangeRate(13000))
            .having((s) => s.draft.lines, 'lines', isEmpty)
            .having((s) => s.draft.startedAt, 'startedAt', _start)
            .having(
              (s) => s.draft.idempotencyKey,
              'key',
              matches(RegExp(r'^[0-9a-f-]{36}$')),
            )
            .having((s) => s.restored, 'restored', isFalse),
      ],
      verify: (_) => expect(store.read(_user), isNull),
    );

    test('every fresh draft gets its own key', () async {
      final a = build();
      await a.start();
      final key = readyState(a).draft.idempotencyKey;
      await a.discardAndStartNew();
      expect(readyState(a).draft.idempotencyKey, isNot(key));
    });

    blocTest<SaleDraftCubit, SaleDraftState>(
      'a saved draft comes back as it was, marked restored, no rate call',
      setUp: () => store.save(_user, savedDraft()),
      build: build,
      act: (c) => c.start(),
      expect: () => [ready(savedDraft(), restored: true)],
      verify: (_) => expect(rate.calls, 0),
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'a stored draft with nothing in it starts fresh',
      setUp: () => store.save(_user, savedDraft(lines: const [])),
      build: build,
      act: (c) => c.start(),
      expect: () => [
        isA<SaleDraftReady>().having((s) => s.restored, 'restored', isFalse),
      ],
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'offline with a saved rate: ready, flagged',
      setUp: () => rate.cachedAt = DateTime.utc(2026, 12, 8),
      build: build,
      act: (c) => c.start(),
      expect: () => [
        isA<SaleDraftReady>().having((s) => s.rateFromCache, 'cache', isTrue),
      ],
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'no rate: failure; retry starts',
      setUp: () => rate.failure = const ApiError(ApiErrorType.network),
      build: build,
      act: (c) async {
        await c.start();
        rate.failure = null;
        await c.start();
      },
      expect: () => [
        const SaleDraftState.failure(ApiError(ApiErrorType.network)),
        const SaleDraftState.starting(),
        isA<SaleDraftReady>(),
      ],
    );
  });

  group('lines', () {
    blocTest<SaleDraftCubit, SaleDraftState>(
      'adding a product adds one; again adds one more; each change is stored',
      build: build,
      seed: () => ready(savedDraft(lines: const [])),
      act: (c) async {
        await c.addProduct(fakeProduct(1));
        await c.addProduct(fakeProduct(1));
      },
      expect: () => [
        ready(
          savedDraft(
            lines: [draftLine(1).copyWith(prices: fakeProduct(1).prices)],
          ),
        ),
        ready(
          savedDraft(
            lines: [
              draftLine(1, quantity: 2).copyWith(prices: fakeProduct(1).prices),
            ],
          ),
        ),
      ],
      verify: (_) {
        final stored = store.read(_user)!;
        expect(stored.lines.single.quantity, 2);
        expect(stored.lines.single.prices.wholesale, isNull, reason: 'no cost');
      },
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'an out-of-stock product is never added; adding stops at the stock',
      build: build,
      seed: () => ready(savedDraft(lines: [draftLine(2, quantity: 6)])),
      act: (c) async {
        await c.addProduct(fakeProduct(5));
        await c.addProduct(fakeProduct(2));
      },
      // Adding A3 again changes nothing (already at its stock of 6).
      expect: () => const <SaleDraftState>[],
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'scanned quantities add up, never above the stock (A3: 6)',
      build: build,
      seed: () => ready(savedDraft(lines: [draftLine(2, quantity: 3)])),
      act: (c) async {
        await c.addProduct(fakeProduct(2), quantity: 2);
        await c.addProduct(fakeProduct(2), quantity: 5);
        await c.addProduct(fakeProduct(1), quantity: 0);
      },
      expect: () => [
        ready(savedDraft(lines: [draftLine(2, quantity: 5)])),
        ready(savedDraft(lines: [draftLine(2, quantity: 6)])),
      ],
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'the quantity is clamped to 1..stock',
      build: build,
      seed: () => ready(savedDraft(lines: [draftLine(2, quantity: 3)])),
      act: (c) async {
        await c.setQuantity(fakeProduct(2).id, 9);
        await c.setQuantity(fakeProduct(2).id, 0);
      },
      expect: () => [
        ready(savedDraft(lines: [draftLine(2, quantity: 6)])),
        ready(savedDraft(lines: [draftLine(2)])),
      ],
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'removing the last line clears the stored draft',
      setUp: () => store.save(_user, savedDraft(lines: [draftLine(1)])),
      build: build,
      seed: () => ready(savedDraft(lines: [draftLine(1)])),
      act: (c) => c.removeLine(fakeProduct(1).id),
      expect: () => [ready(savedDraft(lines: const []))],
      verify: (_) => expect(store.read(_user), isNull),
    );
  });

  group('price override', () {
    final id = fakeProduct(1).id;

    blocTest<SaleDraftCubit, SaleDraftState>(
      'a typed price is kept and flagged; the base price is unchanged',
      build: build,
      seed: () => ready(savedDraft(lines: [draftLine(1)])),
      act: (c) => c.setPrice(id, const Money.syp(560000)),
      expect: () => [
        isA<SaleDraftReady>().having(
          (s) => s.totals.lines.single,
          'line',
          isA<PricedLine>()
              .having((l) => l.unitPrice, 'unit', const Money.syp(560000))
              .having((l) => l.basePrice, 'base', const Money.syp(585000))
              .having((l) => l.overridden, 'overridden', isTrue),
        ),
      ],
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'the base price again, or null, removes the override',
      build: build,
      seed: () => ready(
        savedDraft(lines: [draftLine(1, price: const Money.syp(560000))]),
      ),
      act: (c) async {
        await c.setPrice(id, const Money.syp(585000));
        await c.setPrice(id, const Money.syp(1));
        await c.setPrice(id, null);
      },
      expect: () => [
        ready(savedDraft(lines: [draftLine(1)])),
        ready(savedDraft(lines: [draftLine(1, price: const Money.syp(1))])),
        ready(savedDraft(lines: [draftLine(1)])),
      ],
    );

    test('a price in the other currency is a programmer error', () async {
      final c = build()..emit(ready(savedDraft()));
      expect(
        () => c.setPrice(id, const Money.usdCents(1)),
        throwsArgumentError,
      );
    });

    blocTest<SaleDraftCubit, SaleDraftState>(
      'below cost is an issue only for a user holding the cost without '
      'sellBelowCost',
      build: () => build(permissions: {Permission.viewWholesalePrice}),
      seed: () => ready(
        savedDraft(lines: const []),
        permissions: {Permission.viewWholesalePrice},
      ),
      act: (c) async {
        await c.addProduct(fakeProduct(1));
        await c.setPrice(id, const Money.syp(415999));
      },
      skip: 1,
      expect: () => [
        isA<SaleDraftReady>()
            .having((s) => s.totals.lines.single.issues, 'issues', {
              LineIssue.belowCost,
            })
            .having((s) => s.totals.isValid, 'valid', isFalse),
      ],
    );
  });

  group('currency and tier', () {
    blocTest<SaleDraftCubit, SaleDraftState>(
      'switching currency converts typed prices at the locked rate',
      build: build,
      seed: () => ready(
        savedDraft(lines: [draftLine(1, price: const Money.syp(560000))]),
      ),
      act: (c) async {
        await c.setCurrency(Currency.usd);
        await c.setCurrency(Currency.usd);
      },
      expect: () => [
        ready(
          savedDraft(
            currency: Currency.usd,
            lines: [draftLine(1, price: const Money.usdCents(4308))],
          ),
        ),
      ],
      verify: (_) => expect(store.read(_user)!.currency, Currency.usd),
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'the student tier reprices the lines',
      build: build,
      seed: () => ready(savedDraft(lines: [draftLine(1)])),
      act: (c) async {
        await c.setTier(PriceTier.student);
        await c.setTier(PriceTier.student);
      },
      expect: () => [
        isA<SaleDraftReady>().having(
          (s) => s.totals.total,
          'total',
          const Money.syp(520000),
        ),
      ],
    );

    test('wholesale is not a selling tier', () {
      final c = build()..emit(ready(savedDraft()));
      expect(() => c.setTier(PriceTier.wholesale), throwsArgumentError);
    });
  });

  group('restored', () {
    blocTest<SaleDraftCubit, SaleDraftState>(
      'dismissing the banner keeps the draft',
      build: build,
      seed: () => ready(savedDraft(), restored: true),
      act: (c) => c.dismissRestored(),
      expect: () => [ready(savedDraft())],
    );

    blocTest<SaleDraftCubit, SaleDraftState>(
      'start new drops the stored draft and starts fresh',
      setUp: () => store.save(_user, savedDraft()),
      build: build,
      seed: () => ready(savedDraft(), restored: true),
      act: (c) => c.discardAndStartNew(),
      expect: () => [
        const SaleDraftState.starting(),
        isA<SaleDraftReady>().having((s) => s.draft.lines, 'lines', isEmpty),
      ],
      verify: (_) => expect(store.read(_user), isNull),
    );
  });
}
