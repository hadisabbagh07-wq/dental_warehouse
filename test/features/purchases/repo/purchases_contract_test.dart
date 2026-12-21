import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchases_query_request.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo_impl.dart';
import 'package:dental_warehouse/features/purchases/web_services/purchases_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/dio_for.dart';
import 'fake_laravel_purchases.dart';

typedef PurchasesHarness = ({
  PurchasesRepo repo,
  void Function({required bool admin}) setAdmin,
  void Function({required bool offline}) setOffline,
});

ApiError _err<T>(ApiResult<T> r) => switch (r) {
  Failure(:final error) => error,
  Success() => throw StateError('expected a failure'),
};

void main() {
  runPurchasesContract('FakePurchasesRepo', () {
    var isAdmin = true;
    final repo = FakePurchasesRepo(
      latency: Duration.zero,
      isAdmin: () => isAdmin,
    );
    return (
      repo: repo,
      setAdmin: ({required bool admin}) => isAdmin = admin,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  runPurchasesContract('PurchasesRepoImpl', () {
    final server = FakeLaravelPurchases();
    return (
      repo: PurchasesRepoImpl(PurchasesWebServices(dioFor(server))),
      setAdmin: ({required admin}) => server.admin = admin,
      setOffline: ({required offline}) => server.offline = offline,
    );
  });

  test('PurchasesRepoImpl sends the search and the page', () async {
    final server = FakeLaravelPurchases();
    await PurchasesRepoImpl(PurchasesWebServices(dioFor(server)))
        .purchases(const PurchasesQueryRequest(search: ' A-77 ', page: 2));
    expect(server.requests.single.uri.queryParameters, {
      'search': 'A-77',
      'page': '2',
      'per_page': '15',
    });
  });
}

void runPurchasesContract(String name, PurchasesHarness Function() create) {
  group('$name contract', () {
    late PurchasesHarness h;
    setUp(() => h = create());

    Future<List<String>> numbers(PurchasesQueryRequest q) async => [
      for (final p in (await h.repo.purchases(q)).dataOrNull!.items)
        p.purchaseNumber,
    ];

    test('newest first, rows without lines', () async {
      final page = (await h.repo.purchases(const PurchasesQueryRequest()))
          .dataOrNull!;
      expect(page.items.map((p) => p.id), [3, 2, 1]);
      expect(page.items.every((p) => p.items.isEmpty), isTrue);
      expect(page.items.first.itemsCount, 1);
      expect(page.items.first.totalQuantity, 24);
      expect(page.pagination.total, 3);
    });

    test('search: purchase number, supplier, supplier invoice', () async {
      expect(await numbers(const PurchasesQueryRequest(search: 'A-7781')), [
        'PUR-202612-00001',
      ]);
      expect(await numbers(const PurchasesQueryRequest(search: 'الشام')), [
        'PUR-202612-00003',
      ]);
      expect(await numbers(const PurchasesQueryRequest(search: '00002')), [
        'PUR-202612-00002',
      ]);
      expect(
        await numbers(const PurchasesQueryRequest(search: 'zzz')),
        isEmpty,
      );
    });

    test('pages', () async {
      final second = (await h.repo.purchases(
        const PurchasesQueryRequest(page: 2, perPage: 2),
      )).dataOrNull!;
      expect(second.items.map((p) => p.id), [1]);
      expect(second.pagination.hasMore, isFalse);
    });

    test('one purchase with its lines and stock now; a cancelled one says '
        'who', () async {
      final p = (await h.repo.purchase(1)).dataOrNull!;
      expect(p.supplierInvoiceNumber, 'A-7781');
      expect(p.items.map((i) => i.quantity), [100, 10]);
      expect(p.items.first.stockQuantityNow, 140);
      final cancelled = (await h.repo.purchase(2)).dataOrNull!;
      expect(cancelled.status, PurchaseStatus.cancelled);
      expect(cancelled.cancelledBy, isNotNull);
    });

    test('a missing purchase is not_found', () async {
      final error = _err(await h.repo.purchase(999));
      expect(error.type, ApiErrorType.notFound);
      expect(error.code, ApiCodes.notFound);
    });

    test('a worker gets 403 forbidden', () async {
      h.setAdmin(admin: false);
      expect(
        _err(await h.repo.purchases(const PurchasesQueryRequest())).code,
        ApiCodes.forbidden,
      );
      expect(_err(await h.repo.purchase(1)).code, ApiCodes.forbidden);
    });

    test('offline is a network error', () async {
      h.setOffline(offline: true);
      expect(
        _err(await h.repo.purchases(const PurchasesQueryRequest())).type,
        ApiErrorType.network,
      );
    });
  });
}
