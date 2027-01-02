import 'dart:async';

import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/discount_warning.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../features/invoices/repo/sales_contract_test.dart'
    show admin, worker;
import '../../../helpers/catalog_app.dart' show ScriptedCatalogRepo;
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
      when(() => repo.openDraft(any()))
          .thenAnswer((_) async => const Success(null));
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

    test('opening again after the draft is gone: expired, and a new one '
        'only when asked', () async {
      user = admin;
      final cubit = shared();
      await cubit.open();
      final id = ready(cubit).invoice.id;
      await server.cancel(id);
      await cubit.open();
      expect(cubit.state, const SaleDraftState.expired());
      expect(ids.read(user.id.value), isNull);
      await cubit.open();
      expect(cubit.state, const SaleDraftState.expired());
      await cubit.start();
      expect(ready(cubit).invoice.id, isNot(id));
      expect(ready(cubit).invoice.isDraft, isTrue);
    });

    test('a finished sale is no longer shown', () async {
      final cubit = shared();
      await cubit.open();
      final id = ready(cubit).invoice.id;
      await cubit.addProduct(1);
      await server.finalize(
        id,
        const FinalizeRequest(
          paymentMode: PaymentMode.full,
          paymentCurrency: MoneyCurrency.usd,
        ),
      );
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

    test('a kept draft the server no longer has: expired, then a new one '
        'when asked again', () async {
      await ids.save(user.id.value, 9999);
      final cubit = build();
      await cubit.start();
      expect(cubit.state, const SaleDraftState.expired());
      expect(ids.read(user.id.value), isNull);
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

  group('nothing left in stock', () {
    late ScriptedCatalogRepo catalog;

    Future<SaleDraftCubit> withAllOfProduct1() async {
      catalog = ScriptedCatalogRepo(FakeCatalogRepo(latency: Duration.zero));
      final cubit = SaleDraftCubit(
        server,
        ids,
        userId: user.id.value,
        catalog: catalog,
      );
      await cubit.start();
      await cubit.addProduct(1, quantity: server.stockOf(1));
      catalog.soldOut.add(1);
      return cubit;
    }

    test('one more is refused as sold out, until one is given back', () async {
      final cubit = await withAllOfProduct1();
      final line = ready(cubit).invoice.items.single;
      await cubit.addProduct(1);
      expect(ready(cubit).error?.code, ApiCodes.soldOut);
      expect(ready(cubit).failedAction, SaleAction.quantity);
      expect(ready(cubit).soldOut, {1});
      expect(ready(cubit).invoice.items.single.quantity, line.quantity);
      await cubit.addProduct(2);
      expect(ready(cubit).soldOut, {1}, reason: 'another product');
      await cubit.setQuantity(line.id, line.quantity - 1);
      expect(ready(cubit).soldOut, isEmpty);
    });

    test('a scanned barcode too; reading the draft again forgets it', () async {
      final cubit = await withAllOfProduct1();
      await cubit.scan('6291000000013');
      expect(ready(cubit).error?.code, ApiCodes.soldOut);
      expect(ready(cubit).soldOut, {1});
      await cubit.reload();
      expect(ready(cubit).soldOut, isEmpty);
    });

    test('some left, or the product cannot be read: '
        'the usual refusal', () async {
      final cubit = await withAllOfProduct1();
      catalog.soldOut.clear();
      await cubit.addProduct(1);
      expect(ready(cubit).error?.code, ApiCodes.insufficientStock);
      catalog
        ..soldOut.add(1)
        ..failure = const ApiError(ApiErrorType.network);
      await cubit.addProduct(1);
      expect(ready(cubit).error?.code, ApiCodes.insufficientStock);
      expect(ready(cubit).soldOut, isEmpty);
    });
  });

  group('the price of a line', () {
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
      await cubit.setCustomer(_customer(2));
      final sent = verify(() => repo.update(any(), captureAny())).captured;
      expect(sent.map((r) => (r as UpdateDraftRequest).toJson()), [
        {'customer_id': 2},
      ]);
    });

    test('a line goes to its other price and back', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      MoneyValue usd() =>
          ready(cubit).invoice.items.single.adjustedUnitPrice.usd;
      final id = ready(cubit).invoice.items.single.id;
      final first = usd();
      await cubit.setLineTier(id, PriceTier.second);
      expect(usd(), isNot(first));
      await cubit.setLineTier(id, PriceTier.first);
      expect(usd(), first);
    });

    test('lines start on first and switch one by one; a new customer '
        'changes none', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      await cubit.addProduct(61);
      List<PriceTier?> tiers() => [
        for (final i in ready(cubit).invoice.items) i.priceTier,
      ];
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
      await cubit.setPrice(item.id, MoneyValue.parse(5000, Currency.syp));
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
      await cubit.setPrice(item.id, MoneyValue.parse(5000, Currency.syp));
      final edited = ready(cubit).invoice.items.single;
      expect(
        edited.adjustedUnitPrice.syp,
        MoneyValue.parse(5000, Currency.syp),
      );
      expect(ready(cubit).error, isNull);
    });
  });

  group('25% warning (priceWarningFor)', () {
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
      // Product 1 on "طبيب" (first): 5,990 ل.س.
      expect(
        await cubit.priceWarningFor(item, syp(4000)),
        const LargeDiscount(33),
      );
      expect(await cubit.priceWarningFor(item, syp(4500)), isNull);
      expect(await cubit.priceWarningFor(item, syp(4493)), isNull);
      expect(
        await cubit.priceWarningFor(item, syp(4492)),
        const LargeDiscount(25),
      );
      expect(
        await cubit.priceWarningFor(item, MoneyValue.parse('30', Currency.usd)),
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
        await cubit.setLineTier(
          ready(cubit).invoice.items.single.id,
          PriceTier.second,
        );
        final item = ready(cubit).invoice.items.single;
        final second = (await catalog.product(1)).dataOrNull!.prices.second.syp;
        expect(await cubit.priceWarningFor(item, second), isNull);
        expect(
          await cubit.priceWarningFor(item, syp(1)),
          LargeDiscount((second.units - syp(1).units) * 100 ~/ second.units),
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
        expect(await cubit.priceWarningFor(item, syp(1)), isNull);
        final bare = build();
        expect(await bare.priceWarningFor(item, syp(1)), isNull);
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
      expect(server.cancelReasons, {old: null});
    });

    test('a worker cancels their own draft too, with a reason', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      final old = ready(cubit).invoice.id;
      await cubit.discardAndStartNew(reason: 'الزبون ما بدو');
      expect(ready(cubit).invoice.id, isNot(old));
      expect(ready(cubit).invoice.items, isEmpty);
      expect(server.cancelReasons, {old: 'الزبون ما بدو'});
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

  group('a draft the server no longer has', () {
    late DateTime now;
    setUp(() {
      now = DateTime.utc(2026, 12, 13, 9);
      server = FakeSalesRepo(
        user: () => user,
        latency: Duration.zero,
        now: () => now,
      );
    });

    /// A sale with one line, 120 minutes later.
    Future<SaleDraftCubit> expired() async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      now = now.add(const Duration(minutes: 120));
      return cubit;
    }

    test(
      'a change after 120 minutes: expired, nothing new is opened',
      () async {
        final cubit = await expired();
        await cubit.addProduct(2);
        expect(cubit.state, const SaleDraftState.expired());
        expect(ids.read(user.id.value), isNull);
        // Changes do nothing until the seller starts a new invoice.
        await cubit.addProduct(2);
        expect(cubit.state, const SaleDraftState.expired());
        await cubit.start();
        expect(ready(cubit).invoice.items, isEmpty);
        expect(ids.read(user.id.value), ready(cubit).invoice.id);
      },
    );

    test('reading it again says it expired', () async {
      final cubit = await expired();
      await cubit.reload();
      expect(cubit.state, const SaleDraftState.expired());
    });

    test(
      'a restart with an expired draft says so before opening one',
      () async {
        await expired();
        final restarted = build();
        await restarted.open();
        expect(restarted.state, const SaleDraftState.expired());
        expect(ids.read(user.id.value), isNull);
      },
    );

    test('the catalog looking for it does not open a new one', () async {
      await expired();
      final restarted = build();
      await Future.wait([restarted.resume(), restarted.open()]);
      expect(restarted.state, const SaleDraftState.expired());
    });

    test('"فاتورة جديدة" on an expired draft just opens a new one', () async {
      final cubit = await expired();
      final old = ready(cubit).invoice.id;
      await cubit.discardAndStartNew();
      expect(ready(cubit).invoice.id, isNot(old));
      expect(ready(cubit).error, isNull);
    });
  });

  group('an unfinished sale the device does not know', () {
    Future<int> left({int products = 1}) async {
      final id = (await server.open(const OpenDraftRequest())).dataOrNull!.id;
      for (var p = 1; p <= products; p++) {
        await server.addItem(id, AddItemRequest.product(p, quantity: 1));
      }
      return id;
    }

    test('opening the sale shows it with its lines and keeps its id', () async {
      final id = await left(products: 2);
      final cubit = build();
      await cubit.open();
      expect(ready(cubit).invoice.id, id);
      expect(ready(cubit).invoice.items, hasLength(2));
      expect(ids.read(user.id.value), id);
    });

    test('the draft kept on the device comes first', () async {
      final cubit = build();
      await cubit.start();
      final kept = ready(cubit).invoice.id;
      await left();
      await cubit.open();
      expect(ready(cubit).invoice.id, kept);
    });

    test("another seller's sale is never opened", () async {
      final theirs = await left();
      user = admin;
      final cubit = build();
      await cubit.open();
      expect(ready(cubit).invoice.id, isNot(theirs));
      expect(ready(cubit).invoice.items, isEmpty);
    });

    test('the first product from the catalog does not join it', () async {
      final id = await left();
      final cubit = build();
      await cubit.start();
      expect(ready(cubit).invoice.id, isNot(id));
    });

    test('offline while looking: the failure, and no new draft', () async {
      final id = await left();
      server.offline = true;
      final cubit = build();
      await cubit.open();
      expect(cubit.state, isA<SaleDraftFailure>());
      server.offline = false;
      await cubit.open();
      expect(ready(cubit).invoice.id, id);
    });

    test('the server cannot answer the search: a new sale opens', () async {
      final repo = _MockSaleRepo();
      when(() => repo.openDraft(any())).thenAnswer(
        (_) async =>
            const Failure(ApiError(ApiErrorType.server, statusCode: 500)),
      );
      when(() => repo.open(any())).thenAnswer(
        (_) => server.open(const OpenDraftRequest(priceTier: PriceTier.first)),
      );
      final cubit = SaleDraftCubit(repo, ids, userId: user.id.value);
      await cubit.open();
      expect(ready(cubit).invoice.items, isEmpty);
    });

    test('an answer for the seller who signed out is dropped', () async {
      final sellers = StreamController<int?>.broadcast(sync: true);
      addTearDown(sellers.close);
      await left();
      final cubit = SaleDraftCubit(
        server,
        ids,
        userId: user.id.value,
        sellers: sellers.stream,
      );
      final opening = cubit.open();
      sellers.add(null);
      await opening;
      expect(cubit.state, const SaleDraftState.none());
      expect(ids.read(user.id.value), isNull);
    });
  });

  test('finished forgets the draft id', () async {
    final cubit = build();
    await cubit.start();
    await cubit.finished();
    expect(ids.read(user.id.value), isNull);
  });
}
