import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_caching_services.dart';
import '../repo/sales_contract_test.dart' show admin, worker;

CustomerModel _customer(int id) =>
    fakeCustomers.firstWhere((c) => c.id == CustomerId(id));

void main() {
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

  group('start', () {
    test('opens a new draft and keeps only its id on the device', () async {
      final cubit = build();
      expect(cubit.state, const SaleDraftState.starting());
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

  group('customer type and line prices', () {
    PriceTier? tierOf(SaleDraftCubit cubit, int productId) =>
        ready(cubit).invoice.items
            .firstWhere((i) => i.productId == productId)
            .priceTier;

    test('a walk-in sale: dental on doctor, pharmacy on public', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      await cubit.addProduct(61);
      expect(tierOf(cubit, 1), PriceTier.first);
      expect(tierOf(cubit, 61), PriceTier.second);
    });

    test('a new customer re-prices lines still on list price', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      await cubit.addProduct(61);
      // Customer 9 is a pharmacist: dental stays on doctor, pharmacy
      // moves to the pharmacist price.
      await cubit.setCustomer(_customer(9));
      expect(ready(cubit).invoice.customer?.id, const CustomerId(9));
      expect(tierOf(cubit, 1), PriceTier.first);
      expect(tierOf(cubit, 61), PriceTier.first);
      // Customer 3 is a student: dental on student, pharmacy on public.
      await cubit.setCustomer(_customer(3));
      expect(tierOf(cubit, 1), PriceTier.second);
      expect(tierOf(cubit, 61), PriceTier.second);
    });

    test('a line switched by hand stays when the customer changes', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      final item = ready(cubit).invoice.items.single;
      await cubit.setLineTier(item.id, PriceTier.second);
      expect(tierOf(cubit, 1), PriceTier.second);
      expect(
        ready(cubit).invoice.items.single.adjustedUnitPrice.usd.units,
        isNot(item.adjustedUnitPrice.usd.units),
      );
      await cubit.setCustomer(_customer(2));
      expect(tierOf(cubit, 1), PriceTier.second);
    });

    test('switching a line while offline keeps the sale read-only', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      server.offline = true;
      final item = ready(cubit).invoice.items.single;
      await cubit.setLineTier(item.id, PriceTier.second);
      expect(ready(cubit).offline, isTrue);
      expect(ready(cubit).failedAction, SaleAction.tier);
      expect(tierOf(cubit, 1), PriceTier.first);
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
        await cubit.setLineTier(
          ready(cubit).invoice.items.single.id,
          PriceTier.second,
        );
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

    test('a worker gets 403: the message names the cancel', () async {
      final cubit = build();
      await cubit.start();
      await cubit.addProduct(1);
      final old = ready(cubit).invoice.id;
      await cubit.discardAndStartNew();
      final s = ready(cubit);
      expect(s.invoice.id, old);
      expect(s.failedAction, SaleAction.cancel);
      expect(s.error?.type, ApiErrorType.permission);
    });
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
