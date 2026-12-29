import 'dart:async';

import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/providers/catalog_cart/catalog_cart_cubit.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_caching_services.dart';
import '../../../helpers/fake_connection.dart';
import '../../../helpers/missing_prices.dart';
import '../../../helpers/unit_products.dart';
import '../../invoices/repo/sales_contract_test.dart' show admin;

class _MockSaleRepo extends Mock implements SaleDraftRepo;

ProductModel _product(int id) => fakeCatalog.firstWhere((p) => p.id == id);

void main() {
  setUpAll(() {
    registerFallbackValue(const OpenDraftRequest());
    registerFallbackValue(const AddItemRequest.product(1, quantity: 1));
  });

  late FakeSalesRepo server;
  late _MockSaleRepo repo;
  late SaleDraftIdStore ids;
  late FakeConnection connection;
  late SaleDraftCubit sale;
  late CatalogCartCubit cart;

  /// Every write that reached the server, in order.
  late List<String> sent;

  /// The next write waits for it.
  Completer<void>? gate;

  Future<ApiResult<InvoiceModel>> write(
    String name,
    Future<ApiResult<InvoiceModel>> Function() call,
  ) async {
    sent.add(name);
    if (gate case final g?) await g.future;
    return await call();
  }

  CatalogCartCubit build() {
    sale = SaleDraftCubit(repo, ids, userId: admin.id.value);
    return cart = CatalogCartCubit(sale, connection);
  }

  setUp(() {
    server = FakeSalesRepo(user: () => admin, latency: Duration.zero);
    repo = _MockSaleRepo();
    ids = SaleDraftIdStore(FakeCachingServices());
    connection = FakeConnection();
    sent = [];
    gate = null;
    when(() => repo.draft(any()))
        .thenAnswer((i) => server.draft(i.positionalArguments.single as int));
    when(() => repo.open(any())).thenAnswer(
      (i) => write(
        'open',
        () => server.open(i.positionalArguments.single as OpenDraftRequest),
      ),
    );
    when(() => repo.addItem(any(), any())).thenAnswer((i) {
      final request = i.positionalArguments[1] as AddItemRequest;
      return write(
        'add ${request.productId} x${request.quantity}',
        () => server.addItem(i.positionalArguments.first as int, request),
      );
    });
    when(() => repo.changeQuantity(any(), any(), any())).thenAnswer((i) {
      final [id as int, item as int, quantity as int] = i.positionalArguments;
      return write(
        'quantity x$quantity',
        () => server.changeQuantity(id, item, quantity),
      );
    });
    when(() => repo.removeItem(any(), any())).thenAnswer((i) {
      final [id as int, item as int] = i.positionalArguments;
      return write('remove', () => server.removeItem(id, item));
    });
  });

  tearDown(() async {
    await cart.close();
    await sale.close();
  });

  test('browsing opens no draft; the first product does', () async {
    build();
    await cart.load();
    expect(sent, isEmpty);
    expect(cart.state.invoice, isNull);
    await cart.setQuantity(_product(1), 1);
    expect(sent, ['open', 'add 1 x1']);
    expect(cart.state.quantityOf(1), 1);
    expect(cart.state.productCount, 1);
    expect(cart.state.wanted, isEmpty);
    expect(cart.state.notice, CatalogCartNotice.added(_product(1).name));
  });

  test('each unit of a product counts on its own', () async {
    server = FakeSalesRepo(
      user: () => admin,
      catalog: [unitProduct],
      latency: Duration.zero,
    );
    final [piece, box, _] = unitProduct.units;
    build();
    await cart.load();
    expect(cart.state.unitOnInvoice(unitProduct), isNull);
    await cart.setQuantity(unitProduct, 1, unit: box);
    expect(
      cart.state.notice,
      CatalogCartNotice.added(unitProduct.name, unit: 'علبة'),
    );
    expect(cart.state.unitOnInvoice(unitProduct), box);
    await cart.setQuantity(unitProduct, 3, unit: piece);
    expect(cart.state.quantityOf(1, box), 1);
    expect(cart.state.quantityOf(1, piece), 3);
    expect(cart.state.invoice!.items, hasLength(2));
    await cart.setQuantity(unitProduct, 0, unit: piece);
    expect(cart.state.quantityOf(1, piece), 0);
    expect(cart.state.quantityOf(1, box), 1);
  });

  test('a draft left open earlier shows at start', () async {
    build();
    await cart.setQuantity(_product(1), 2);
    await cart.close();
    await sale.close();
    build();
    await cart.load();
    await pumpEventQueue();
    expect(cart.state.quantityOf(1), 2);
    expect(sent.where((s) => s == 'open'), hasLength(1));
  });

  test('a kept draft that is gone is forgotten, no new one opens', () async {
    await ids.save(admin.id.value, 9999);
    build();
    await cart.load();
    expect(sent, isEmpty);
    expect(ids.read(admin.id.value), isNull);
    expect(cart.state.invoice, isNull);
    expect(cart.state.canEdit, isTrue);
  });

  test('fast taps on one product become one request with the last '
      'quantity', () async {
    build();
    await cart.setQuantity(_product(1), 1);
    sent.clear();
    final g = gate = Completer<void>();
    final first = cart.setQuantity(_product(1), 2);
    await pumpEventQueue();
    for (final quantity in [3, 4, 5]) {
      unawaited(cart.setQuantity(_product(1), quantity));
    }
    expect(cart.state.quantityOf(1), 5, reason: 'shown at once');
    expect(sent, ['quantity x2'], reason: 'one at a time');
    g.complete();
    await first;
    expect(sent, ['quantity x2', 'quantity x5']);
    expect(cart.state.quantityOf(1), 5);
    expect(cart.state.notice, isNull, reason: 'told on the first add only');
  });

  test('taps on several products go one after the other', () async {
    build();
    final g = gate = Completer<void>();
    final first = cart.setQuantity(_product(1), 1);
    unawaited(cart.setQuantity(_product(2), 1));
    unawaited(cart.setQuantity(_product(3), 1));
    await pumpEventQueue();
    expect(sent, ['open']);
    g.complete();
    await first;
    expect(sent, ['open', 'add 1 x1', 'add 2 x1', 'add 3 x1']);
    expect(cart.state.productCount, 3);
  });

  test('zero takes the product off the invoice', () async {
    build();
    await cart.setQuantity(_product(1), 1);
    await cart.setQuantity(_product(1), 0);
    expect(sent.last, 'remove');
    expect(cart.state.quantityOf(1), 0);
    expect(cart.state.productCount, 0);
  });

  test('refused: back to the server quantity, with the reason', () async {
    build();
    await cart.setQuantity(_product(1), 2);
    await cart.setQuantity(_product(1), 9999);
    expect(cart.state.quantityOf(1), 2);
    expect(cart.state.wanted, isEmpty);
    expect(
      cart.state.notice,
      isA<CatalogCartRefused>()
          .having((n) => n.error.code, 'code', ApiCodes.insufficientStock)
          .having((n) => n.action, 'action', SaleAction.quantity),
    );
    expect((sale.state as SaleDraftReady).error, isNull);
    await cart.setQuantity(_product(1), 3);
    expect(cart.state.quantityOf(1), 3, reason: 'still usable');
  });

  test('the draft expired: told once, not added twice', () async {
    build();
    await cart.setQuantity(_product(1), 1);
    await server.cancel(cart.state.invoice!.id);
    await cart.setQuantity(_product(2), 1);
    expect(cart.state.productCount, 0);
    expect(
      cart.state.notice,
      isA<CatalogCartRefused>().having(
        (n) => n.error.code,
        'code',
        ApiCodes.draftNotFound,
      ),
    );
    await cart.setQuantity(_product(2), 1);
    expect(cart.state.quantityOf(2), 1);
  });

  test('the first price is missing: the line starts on the second', () async {
    server = FakeSalesRepo(
      user: () => admin,
      catalog: missingPriceProducts,
      latency: Duration.zero,
    );
    build();
    await cart.setQuantity(firstMissing, 1);
    await cart.setQuantity(secondMissing, 1);
    expect(cart.state.invoice!.items.map((i) => i.priceTier), [
      PriceTier.second,
      PriceTier.first,
    ]);
    // `first` is the server's own start, so it is not sent.
    final requests = verify(() => repo.addItem(any(), captureAny())).captured;
    expect(
      [for (final r in requests.cast<AddItemRequest>()) r.priceTier],
      [PriceTier.second, null],
    );
  });

  group('offline', () {
    test('a call that finds no connection stops editing until the draft is '
        'read again', () async {
      build();
      await cart.setQuantity(_product(1), 1);
      server.offline = true;
      await cart.setQuantity(_product(1), 2);
      expect(cart.state.canEdit, isFalse);
      expect(cart.state.quantityOf(1), 1);
      sent.clear();
      await cart.setQuantity(_product(1), 3);
      expect(sent, isEmpty);
      await cart.reconnect();
      expect(cart.state.canEdit, isFalse, reason: 'still no server');
      server.offline = false;
      await cart.reconnect();
      expect(cart.state.canEdit, isTrue);
      expect(sent, isEmpty, reason: 'nothing is sent again by itself');
    });

    test('no network at start, then the network returns', () async {
      connection.set(connected: false);
      build();
      await cart.load();
      expect(cart.state.canEdit, isFalse);
      connection.set(connected: true);
      await pumpEventQueue();
      expect(cart.state.canEdit, isTrue);
    });

    test('losing the network stops editing at once', () async {
      build();
      await cart.load();
      connection.set(connected: false);
      await pumpEventQueue();
      expect(cart.state.canEdit, isFalse);
    });

    test('the first draft cannot open: told, and the next try works after '
        'the connection returns', () async {
      build();
      server.offline = true;
      await cart.setQuantity(_product(1), 1);
      expect(cart.state.notice, isA<CatalogCartRefused>());
      expect(cart.state.canEdit, isFalse);
      server.offline = false;
      await cart.reconnect();
      expect(cart.state.canEdit, isTrue);
      await cart.setQuantity(_product(1), 1);
      expect(cart.state.quantityOf(1), 1);
    });
  });
}
