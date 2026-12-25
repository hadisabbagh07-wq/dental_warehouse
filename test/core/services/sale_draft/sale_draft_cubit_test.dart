import 'dart:async';

import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../features/invoices/repo/sales_contract_test.dart'
    show admin, worker;
import '../../../helpers/fake_caching_services.dart';

CustomerModel _customer(int id) =>
    fakeCustomers.firstWhere((c) => c.id == CustomerId(id));

class _MockSaleRepo extends Mock implements SaleDraftRepo;

void main() {
  setUpAll(() {
    registerFallbackValue(const OpenDraftRequest());
    registerFallbackValue(const UpdateDraftRequest());
  });

  late AppUserModel user;
  late FakeSalesRepo server;
  late SaleDraftIdStore ids;

  SaleDraftCubit build() => SaleDraftCubit(server, ids, userId: user.id.value);

  SaleDraftReady ready(SaleDraftCubit c) => c.state as SaleDraftReady;

  setUp(() {
    user = worker;
    server = FakeSalesRepo(user: () => user, latency: Duration.zero);
    ids = SaleDraftIdStore(FakeCachingServices());
  });

  group('shared by the whole app', () {
    late StreamController<int?> sellers;
    setUp(() => sellers = StreamController.broadcast(sync: true));
    tearDown(() => sellers.close());

    SaleDraftCubit shared() => SaleDraftCubit(
      server,
      ids,
      userId: user.id.value,
      sellers: sellers.stream,
    );

    test('two openings at once open one draft', () async {
      final repo = _MockSaleRepo();
      when(() => repo.open(any())).thenAnswer(
        (_) => server.open(const OpenDraftRequest(priceTier: PriceTier.first)),
      );
      final cubit = SaleDraftCubit(repo, ids, userId: user.id.value);
      await Future.wait([cubit.open(), cubit.open()]);
      expect(ready(cubit).invoice.isDraft, isTrue);
      verify(() => repo.open(any())).called(1);
    });

    test('opening again keeps showing the draft while it is read', () async {
      final cubit = shared();
      await cubit.open();
      await cubit.addProduct(1);
      final seen = <SaleDraftState>[];
      final sub = cubit.stream.listen(seen.add);
      await cubit.open();
      await sub.cancel();
      expect(seen, everyElement(isA<SaleDraftReady>()));
      expect(ready(cubit).invoice.items.single.productId, 1);
      expect(ready(cubit).canEdit, isTrue);
    });

    test('opening again after the draft is gone starts a new one', () async {
      user = admin;
      final cubit = shared();
      await cubit.open();
      final id = ready(cubit).invoice.id;
      await server.cancel(id);
      await cubit.open();
      expect(ready(cubit).invoice.id, isNot(id));
      expect(ready(cubit).invoice.isDraft, isTrue);
    });

    test('a finished sale is no longer shown', () async {
      final cubit = shared();
      await cubit.open();
      final id = ready(cubit).invoice.id;
      await cubit.finished();
      expect(cubit.state, const SaleDraftState.none());
      expect(ids.read(user.id.value), isNull);
      await cubit.open();
      expect(ready(cubit).invoice.id, isNot(id));
    });

    test('signing out forgets the draft; its id waits on the device', () async {
      final cubit = shared();
      await cubit.open();
      final id = ready(cubit).invoice.id;
      sellers.add(null);
      expect(cubit.state, const SaleDraftState.none());
      expect(ids.read(user.id.value), id);
      await cubit.open();
      expect(cubit.state, const SaleDraftState.none());
      sellers.add(user.id.value);
      await cubit.open();
      expect(ready(cubit).invoice.id, id);
    });

    test('an answer for the seller who signed out is dropped', () async {
      final cubit = shared();
      await cubit.open();
      final adding = cubit.addProduct(1);
      sellers.add(null);
      await adding;
      expect(cubit.state, const SaleDraftState.none());
      await cubit.close();
    });
  });

  group('start', () {
    test('opens a new draft and keeps only its id on the device', () async {
      final cubit = build();
      expect(cubit.state, const SaleDraftState.none());
      await cubit.start();
      final s = ready(cubit);
      expect(s.invoice.isDraft, isTrue);
      expect(s.invoice.items, isEmpty);
      expect(ids.read(user.id.value), s.invoice.id);
      expect(s.canEdit, isTrue);
    });

    test('reopens the draft kept on the device', () async {
      final first = build();
      await first.start();
      await first.addProduct(1);
      final id = ready(first).invoice.id;

      final again = build();
      await again.start();
      expect(ready(again).invoice.id, id);
      expect(ready(again).invoice.items.single.productId, 1);
    });

    test('a kept draft the server no longer has opens a new one', () async {
      await ids.save(user.id.value, 9999);
      final cubit = build();
      await cubit.start();
      final id = ready(cubit).invoice.id;
      expect(id, isNot(9999));
      expect(ids.read(user.id.value), id);
    });

    test('offline: the failure, the kept id stays for later', () async {
      await ids.save(user.id.value, 9999);
      server.offline = true;
      final cubit = build();
      await cubit.start();
      expect(
        cubit.state,
        const SaleDraftState.failure(ApiError(ApiErrorType.network)),
      );
      expect(ids.read(user.id.value), 9999);
    });
  });

  group('lines', () {
    test('adding the same product again adds to its line', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      await cubit.addProduct(1, quantity: 2);
      final item = ready(cubit).invoice.items.single;
      expect(item.productId, 1);
      expect(item.quantity, 3);
    });

    test('quantity and remove go through the server', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      await cubit.addProduct(2);
      final first = ready(cubit).invoice.items.first;
      await cubit.setQuantity(first.id, 4);
      expect(ready(cubit).invoice.items.first.quantity, 4);
      await cubit.removeItem(first.id);
      expect(ready(cubit).invoice.items.map((i) => i.productId), [2]);
    });

    test('more than the stock: the server error, nothing changed', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1, quantity: 100000);
      final s = ready(cubit);
      expect(s.invoice.items, isEmpty);
      expect(s.error?.code, ApiCodes.insufficientStock);
      expect(s.failedAction, SaleAction.add);
      expect(s.offline, isFalse);
    });
  });

  group('v12: one price for the invoice', () {
    MoneyValue usdOf(SaleDraftCubit cubit) =>
        ready(cubit).invoice.items.first.adjustedUnitPrice.usd;

    test('a sale starts on the first price, for every category', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      await cubit.addProduct(61);
      final invoice = ready(cubit).invoice;
      expect(invoice.priceTier, PriceTier.first);
      expect(invoice.hasLinePrices, isFalse);
      expect(invoice.items.map(invoice.tierOf).toSet(), {PriceTier.first});
    });

    test('the seller switches every line and back', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      final first = usdOf(cubit);
      await cubit.setInvoiceTier(PriceTier.second);
      expect(ready(cubit).invoice.priceTier, PriceTier.second);
      expect(usdOf(cubit), isNot(first));
      await cubit.setInvoiceTier(PriceTier.first);
      expect(usdOf(cubit), first);
    });

    test('choosing or changing the customer keeps the price', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      await cubit.setCustomer(_customer(3));
      expect(ready(cubit).invoice.priceTier, PriceTier.first);
      await cubit.setInvoiceTier(PriceTier.second);
      final second = usdOf(cubit);
      await cubit.setCustomer(_customer(2));
      expect(ready(cubit).invoice.customer?.id, const CustomerId(2));
      expect(ready(cubit).invoice.priceTier, PriceTier.second);
      expect(usdOf(cubit), second);
    });

    test('a customer change never sends price_tier: the server would '
        'move every line to it', () async {
      final repo = _MockSaleRepo();
      when(() => repo.open(any())).thenAnswer(
        (i) => server.open(i.positionalArguments.first as OpenDraftRequest),
      );
      when(() => repo.update(any(), any())).thenAnswer(
        (i) => server.update(
          i.positionalArguments[0] as int,
          i.positionalArguments[1] as UpdateDraftRequest,
        ),
      );
      final cubit = SaleDraftCubit(repo, ids, userId: user.id.value);
      await cubit.start();
      final opened =
          verify(() => repo.open(captureAny())).captured.single
              as OpenDraftRequest;
      expect(opened.toJson(), {'price_tier': 'first'});
      await cubit.setInvoiceTier(PriceTier.second);
      await cubit.setCustomer(_customer(2));
      final sent = verify(() => repo.update(any(), captureAny())).captured;
      expect(sent.map((r) => (r as UpdateDraftRequest).toJson()), [
        {'price_tier': 'second'},
        {'customer_id': 2},
      ]);
    });

    test('switching while offline makes the sale read-only', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      server.offline = true;
      await cubit.setInvoiceTier(PriceTier.second);
      expect(ready(cubit).offline, isTrue);
      expect(ready(cubit).failedAction, SaleAction.tier);
      expect(ready(cubit).invoice.priceTier, PriceTier.first);
    });
  });

  group('a server with per-line prices', () {
    setUp(
      () => server = FakeSalesRepo(
        user: () => user,
        latency: Duration.zero,
        linePrices: true,
      ),
    );

    test('lines start on first and switch one by one; a new customer '
        'changes none', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      await cubit.addProduct(61);
      List<PriceTier?> tiers() => [
        for (final i in ready(cubit).invoice.items) i.priceTier,
      ];
      expect(ready(cubit).invoice.hasLinePrices, isTrue);
      expect(tiers(), [PriceTier.first, PriceTier.first]);
      await cubit.setLineTier(
        ready(cubit).invoice.items.last.id,
        PriceTier.second,
      );
      expect(tiers(), [PriceTier.first, PriceTier.second]);
      await cubit.setCustomer(_customer(3));
      expect(ready(cubit).invoice.customer?.id, const CustomerId(3));
      expect(tiers(), [PriceTier.first, PriceTier.second]);
    });

    test('switching a line while offline makes the sale read-only', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      server.offline = true;
      final item = ready(cubit).invoice.items.single;
      await cubit.setLineTier(item.id, PriceTier.second);
      expect(ready(cubit).offline, isTrue);
      expect(ready(cubit).failedAction, SaleAction.tier);
      expect(ready(cubit).invoice.items.single.priceTier, PriceTier.first);
    });
  });

  group('price edit', () {
    test('a worker gets 403: the message names the price edit', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      final item = ready(cubit).invoice.items.single;
      await cubit.setPrice(item.id, MoneyValue.parse(500000, Currency.syp));
      final s = ready(cubit);
      expect(s.error?.type, ApiErrorType.permission);
      expect(s.failedAction, SaleAction.price);
      expect(s.invoice.items.single.adjustedUnitPrice, item.adjustedUnitPrice);
    });

    test('an admin edits the unit price in the shown currency', () async {
      user = admin;
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      final item = ready(cubit).invoice.items.single;
      await cubit.setPrice(item.id, MoneyValue.parse(500000, Currency.syp));
      final edited = ready(cubit).invoice.items.single;
      expect(
        edited.adjustedUnitPrice.syp,
        MoneyValue.parse(500000, Currency.syp),
      );
      expect(ready(cubit).error, isNull);
    });
  });

  group('25% warning (largeDiscountFor)', () {
    late FakeCatalogRepo catalog;
    SaleDraftCubit withCatalog() =>
        SaleDraftCubit(server, ids, userId: user.id.value, catalog: catalog);
    MoneyValue syp(int v) => MoneyValue.parse(v, Currency.syp);

    setUp(() {
      user = admin;
      catalog = FakeCatalogRepo(latency: Duration.zero);
    });

    test('more than 25% below the list price: the percent, '
        'rounded down; up to 25%: none', () async {
      final cubit = withCatalog();
      await cubit.start();
      await cubit.addProduct(1);
      final item = ready(cubit).invoice.items.single;
      // Product 1 on "طبيب" (first): 585,000 ل.س.
      expect(await cubit.largeDiscountFor(item, syp(400000)), 31);
      expect(await cubit.largeDiscountFor(item, syp(450000)), isNull);
      expect(await cubit.largeDiscountFor(item, syp(438750)), isNull);
      expect(await cubit.largeDiscountFor(item, syp(438740)), 25);
      expect(
        await cubit.largeDiscountFor(
          item,
          MoneyValue.parse('30', Currency.usd),
        ),
        isNotNull,
        reason: 'compared in the currency the price was typed in',
      );
    });

    test(
      'compares with the list price of the price name the line is on',
      () async {
        final cubit = withCatalog();
        await cubit.start();
        await cubit.addProduct(1);
        await cubit.setInvoiceTier(PriceTier.second);
        final item = ready(cubit).invoice.items.single;
        final second = (await catalog.product(1)).dataOrNull!.prices.second.syp;
        expect(await cubit.largeDiscountFor(item, second), isNull);
        expect(
          await cubit.largeDiscountFor(item, syp(1)),
          (second.units - syp(1).units) * 100 ~/ second.units,
        );
      },
    );

    test(
      'no list price (offline, no catalog): no warning, never blocks',
      () async {
        final cubit = withCatalog();
        await cubit.start();
        await cubit.addProduct(1);
        final item = ready(cubit).invoice.items.single;
        catalog.offline = true;
        expect(await cubit.largeDiscountFor(item, syp(1)), isNull);
        final bare = build();
        expect(await bare.largeDiscountFor(item, syp(1)), isNull);
        await bare.close();
      },
    );
  });

  group('offline', () {
    test('a change without a connection makes the sale read-only', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      server.offline = true;
      await cubit.addProduct(2);
      expect(ready(cubit).offline, isTrue);
      expect(ready(cubit).canEdit, isFalse);

      // Nothing is sent while read-only, even once the server is back.
      server.offline = false;
      await cubit.addProduct(2);
      expect(ready(cubit).invoice.items, hasLength(1));

      await cubit.reload();
      expect(ready(cubit).offline, isFalse);
      await cubit.addProduct(2);
      expect(ready(cubit).invoice.items, hasLength(2));
    });
  });

  group('start new', () {
    test('an admin cancels the draft and gets a new one', () async {
      user = admin;
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      final old = ready(cubit).invoice.id;
      await cubit.discardAndStartNew();
      final s = ready(cubit);
      expect(s.invoice.id, isNot(old));
      expect(s.invoice.items, isEmpty);
      expect(ids.read(user.id.value), s.invoice.id);
    });

    test('a worker cancels their own draft too', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      final old = ready(cubit).invoice.id;
      await cubit.discardAndStartNew();
      expect(ready(cubit).invoice.id, isNot(old));
      expect(ready(cubit).invoice.items, isEmpty);
    });

    test(
      'a refused cancel (403) keeps the draft and names the cancel',
      () async {
        final cubit = build();
        await cubit.start();
        await cubit.addProduct(1);
        final old = ready(cubit).invoice.id;
        server.failure = const ApiError(
          ApiErrorType.permission,
          statusCode: 403,
          code: ApiCodes.forbidden,
        );
        await cubit.discardAndStartNew();
        final s = ready(cubit);
        expect(s.invoice.id, old);
        expect(s.failedAction, SaleAction.cancel);
        expect(s.error?.type, ApiErrorType.permission);
      },
    );
  });

  test('a draft the server dropped is replaced by a new one', () async {
    user = admin;
    final cubit = build();
    await cubit.start();
    final old = ready(cubit).invoice.id;
    // Cancelled elsewhere (another device of the same admin).
    await server.cancel(old);
    await cubit.addProduct(1);
    final s = ready(cubit);
    expect(s.invoice.id, isNot(old));
    expect(ids.read(user.id.value), s.invoice.id);
  });

  test('finished forgets the draft id', () async {
    final cubit = build();
    await cubit.start();
    await cubit.finished();
    expect(ids.read(user.id.value), isNull);
  });
}
