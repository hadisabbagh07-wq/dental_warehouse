import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo_impl.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:dental_warehouse/features/customers/web_services/customers_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_laravel_customers.dart';

/// `repo` and `admin` are the same object, seen through each interface.
typedef Harness = ({
  CustomersRepo repo,
  CustomerAdminRepo admin,
  void Function({required bool offline}) setOffline,
  int Function() requestCount,
});

typedef Factory = Harness Function(Set<Permission> permissions, int pageSize);

CustomerDraft draft({
  String name = 'د. ياسر عبد الله',
  String shopName = 'صيدلية الحياة',
}) => CustomerDraft.validate(
  name: name,
  priceTier: PriceTier.first,
  phone: '0944999000',
  shopName: shopName,
  address: 'دمشق - المالكي',
).valueOrNull!;

void main() {
  runContract('FakeCustomersRepo', (permissions, pageSize) {
    var calls = 0;
    final repo = FakeCustomersRepo(
      permissions: () async {
        calls++;
        return permissions;
      },
      latency: Duration.zero,
      pageSize: pageSize,
    );
    return (
      repo: repo,
      admin: repo,
      setOffline: ({required offline}) => repo.offline = offline,
      requestCount: () => calls,
    );
  });

  runContract('CustomersRepoImpl', (permissions, pageSize) {
    final server = FakeLaravelCustomers(
      permissions: permissions,
      pageSize: pageSize,
    );
    final dio = RequestConfiguration.createDio(
      config: AppConfig.resolve(
        flavor: Flavor.dev,
        apiBaseUrl: 'https://api.example.com',
        useFakeData: false,
      ),
      tokens: InMemoryTokenService('1|t'),
      adapter: server,
    );
    final repo = CustomersRepoImpl(CustomersWebServices(dio));
    return (
      repo: repo,
      admin: repo,
      setOffline: ({required offline}) => server.offline = offline,
      requestCount: () => server.requests.length,
    );
  });
}

ApiErrorType? typeOf(ApiResult<Object?> result) => result.errorOrNull?.type;

void runContract(String name, Factory create) {
  final worker = defaultPermissionsFor(Role.worker);
  final admin = defaultPermissionsFor(Role.admin);

  group('$name contract', () {
    test('lists the customers with the server pagination', () async {
      final page = (await create(worker, 20).repo.list()).dataOrNull!;
      expect(page.items, fakeCustomers);
      expect(page.pagination.total, fakeCustomers.length);
      expect(page.pagination.hasMore, isFalse);
    });

    test('searches by name, phone and shop name; pages', () async {
      final repo = create(worker, 3).repo;
      Future<List<CustomerId>> ids(String q) async =>
          (await repo.list(query: q)).dataOrNull!.items
              .map((c) => c.id)
              .toList();

      expect(await ids('حداد'), [const CustomerId(2)]);
      expect(await ids('  حداد '), [const CustomerId(2)], reason: 'trimmed');
      expect(await ids('0955111222'), [const CustomerId(3)]);
      expect(await ids('صيدلية الحياة'), [const CustomerId(9)]);
      expect(await ids('لا يوجد'), isEmpty);

      final first = (await repo.list()).dataOrNull!;
      expect(first.items, hasLength(3));
      expect(first.pagination.hasMore, isTrue);
      final last = (await repo.list(page: 3)).dataOrNull!;
      expect(last.items, hasLength(fakeCustomers.length - 6));
      expect(last.pagination.hasMore, isFalse);
    });

    test('filters by price tier, with or without a search', () async {
      final repo = create(worker, 20).repo;
      Future<List<int>> ids({String q = '', PriceTier? tier}) async =>
          (await repo.list(
            query: q,
            priceTier: tier,
          )).dataOrNull!.items.map((c) => c.id.value).toList();

      expect(await ids(tier: PriceTier.second), [3, 6, 7]);
      expect(await ids(tier: PriceTier.first), [1, 2, 4, 5, 8, 9]);
      expect(await ids(q: 'رنا', tier: PriceTier.first), isEmpty);
      expect(await ids(q: 'رنا', tier: PriceTier.second), [6]);
    });

    test('a worker adds a customer', () async {
      final repo = create(worker, 20).repo;
      final created = (await repo.create(draft())).dataOrNull!;
      expect(created.name, 'د. ياسر عبد الله');
      expect(created.priceTier, PriceTier.first);
      expect(created.priceTierLabel, 'السعر الأول');
      expect(created.shopName, 'صيدلية الحياة');
      expect((await repo.get(created.id)).dataOrNull, created);
    });

    test('a worker edit gets the 403 Laravel answers today', () async {
      final repo = create(worker, 20).repo;
      final result = await repo.update(const CustomerId(2), draft());
      expect(typeOf(result), ApiErrorType.permission);
      expect(result.errorOrNull?.statusCode, 403);
      expect(
        (await repo.get(const CustomerId(2))).dataOrNull,
        fakeCustomers[1],
      );
    });

    test('an admin edits a customer and can clear the shop name', () async {
      final repo = create(admin, 20).repo;
      final edited = (await repo.update(
        const CustomerId(2),
        draft(name: 'د. ليلى حداد', shopName: ''),
      )).dataOrNull!;
      expect(edited.id, const CustomerId(2));
      expect(edited.name, 'د. ليلى حداد');
      expect(edited.priceTier, PriceTier.first);
      expect(edited.shopName, isNull);
      expect((await repo.get(const CustomerId(2))).dataOrNull, edited);
    });

    test('a missing customer is a notFound error', () async {
      final h = create(admin, 20);
      const missing = CustomerId(999);
      expect(typeOf(await h.repo.get(missing)), ApiErrorType.notFound);
      expect(
        typeOf(await h.repo.update(missing, draft())),
        ApiErrorType.notFound,
      );
      expect(typeOf(await h.admin.delete(missing)), ApiErrorType.notFound);
    });

    test('a worker cannot delete; an admin can', () async {
      expect(
        typeOf(await create(worker, 20).admin.delete(const CustomerId(1))),
        ApiErrorType.permission,
      );
      final h = create(admin, 20);
      expect((await h.admin.delete(const CustomerId(2))).isSuccess, isTrue);
      expect(
        typeOf(await h.repo.get(const CustomerId(2))),
        ApiErrorType.notFound,
      );
    });

    test('offline calls fail with a network error', () async {
      final h = create(admin, 20)..setOffline(offline: true);
      expect(typeOf(await h.repo.list()), ApiErrorType.network);
      expect(typeOf(await h.repo.create(draft())), ApiErrorType.network);
    });
  });
}
