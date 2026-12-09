import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/customers/data/api_customer_repository.dart';
import 'package:dental_warehouse/features/customers/data/fake_customer_repository.dart';
import 'package:dental_warehouse/features/customers/data/fake_customers.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:dental_warehouse/features/customers/domain/customer_draft.dart';
import 'package:dental_warehouse/features/customers/domain/customer_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_laravel_customers.dart';

typedef Harness = ({
  CustomerRepository repo,
  void Function({required bool offline}) setOffline,
});

typedef Factory = Harness Function(Set<Permission> permissions, int pageSize);

CustomerDraft draft({
  String name = 'عيادة الأمل',
  String phone = '0944000111',
}) => CustomerDraft.validate(
  name: name,
  type: CustomerType.clinic,
  phone: phone,
  organization: 'عيادة الأمل',
).valueOrNull!;

void main() {
  runContract('FakeCustomerRepository', (permissions, pageSize) {
    final repo = FakeCustomerRepository(
      permissions: () async => permissions,
      latency: Duration.zero,
      pageSize: pageSize,
    );
    return (
      repo: repo,
      setOffline: ({required offline}) => repo.offline = offline,
    );
  });

  runContract('ApiCustomerRepository', (permissions, pageSize) {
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
    return (
      repo: ApiCustomerRepository(dio),
      setOffline: ({required offline}) => server.offline = offline,
    );
  });
}

void runContract(String name, Factory create) {
  final worker = defaultPermissionsFor(Role.worker);
  final admin = defaultPermissionsFor(Role.admin);

  group('$name contract', () {
    test('lists the customers, without credit limits for a worker', () async {
      final page = (await create(worker, 20).repo.list()).valueOrNull!;
      expect(page.customers, hasLength(fakeCustomers.length));
      expect(page.hasMore, isFalse);
      expect(page.customers.every((c) => c.creditLimit == null), isTrue);
    });

    test('an admin sees credit limits', () async {
      final first = (await create(admin, 20).repo.get(const CustomerId(1)))
          .valueOrNull!;
      expect(first.creditLimit, fakeCustomers.first.creditLimit);
    });

    test('searches by name, phone and organization; pages', () async {
      final repo = create(worker, 3).repo;
      Future<List<CustomerId>> ids(String q) async =>
          (await repo.list(query: q)).valueOrNull!.customers
              .map((c) => c.id)
              .toList();

      expect(await ids('حداد'), [const CustomerId(2)]);
      expect(await ids('0955111222'), [const CustomerId(3)]);
      expect(await ids('جامعة دمشق'), [const CustomerId(3)]);
      expect(await ids('لا يوجد'), isEmpty);

      final first = (await repo.list()).valueOrNull!;
      expect(first.customers, hasLength(3));
      expect(first.hasMore, isTrue);
      final last = (await repo.list(page: 3)).valueOrNull!;
      expect(last.customers, hasLength(fakeCustomers.length - 6));
      expect(last.hasMore, isFalse);
    });

    test('a worker adds and edits a customer', () async {
      final repo = create(worker, 20).repo;
      final created = (await repo.create(draft())).valueOrNull!;
      expect(created.name, 'عيادة الأمل');
      expect(created.organization, 'عيادة الأمل');
      expect((await repo.get(created.id)).valueOrNull, created);

      final edited = (await repo.update(
        created.id,
        draft(name: 'عيادة الأمل الجديدة'),
      )).valueOrNull!;
      expect(edited.name, 'عيادة الأمل الجديدة');
      expect(edited.id, created.id);
    });

    test('a missing customer is NotFoundFailure', () async {
      final repo = create(admin, 20).repo;
      expect(
        (await repo.get(const CustomerId(999))).failureOrNull,
        const NotFoundFailure(),
      );
      expect(
        (await repo.update(const CustomerId(999), draft())).failureOrNull,
        const NotFoundFailure(),
      );
      expect(
        (await repo.delete(const CustomerId(999))).failureOrNull,
        const NotFoundFailure(),
      );
    });

    test('a worker cannot change a credit limit or delete', () async {
      final repo = create(worker, 20).repo;
      expect(
        (await repo.setCreditLimit(
          const CustomerId(1),
          const CreditLimit(),
        )).failureOrNull,
        const PermissionFailure(),
      );
      expect(
        (await repo.delete(const CustomerId(1))).failureOrNull,
        const PermissionFailure(),
      );
    });

    test('an admin changes a credit limit and deletes', () async {
      final repo = create(admin, 20).repo;
      const limit = CreditLimit(
        usd: Money.usdCents(20000),
        syp: Money.syp(750000),
      );
      final updated = (await repo.setCreditLimit(
        const CustomerId(2),
        limit,
      )).valueOrNull!;
      expect(updated.creditLimit, limit);

      expect((await repo.delete(const CustomerId(2))).isSuccess, isTrue);
      expect(
        (await repo.get(const CustomerId(2))).failureOrNull,
        const NotFoundFailure(),
      );
    });

    test('offline calls fail with NetworkFailure', () async {
      final h = create(admin, 20)..setOffline(offline: true);
      expect((await h.repo.list()).failureOrNull, const NetworkFailure());
      expect(
        (await h.repo.create(draft())).failureOrNull,
        const NetworkFailure(),
      );
    });
  });
}
