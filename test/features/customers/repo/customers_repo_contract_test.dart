import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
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
  String name = 'عيادة الأمل',
  String phone = '0944000111',
}) => CustomerDraft.validate(
  name: name,
  type: CustomerType.clinic,
  phone: phone,
  organization: 'عيادة الأمل',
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
    test('lists the customers, without credit limits for a worker', () async {
      final page = (await create(worker, 20).repo.list()).dataOrNull!;
      expect(page.customers, hasLength(fakeCustomers.length));
      expect(page.hasMore, isFalse);
      expect(page.customers.every((c) => c.creditLimit == null), isTrue);
    });

    test('an admin sees credit limits', () async {
      final first = (await create(admin, 20).repo.get(const CustomerId(1)))
          .dataOrNull!;
      expect(first.creditLimit, fakeCustomers.first.creditLimit);
    });

    test('searches by name, phone and organization; pages', () async {
      final repo = create(worker, 3).repo;
      Future<List<CustomerId>> ids(String q) async =>
          (await repo.list(query: q)).dataOrNull!.customers
              .map((c) => c.id)
              .toList();

      expect(await ids('حداد'), [const CustomerId(2)]);
      expect(await ids('  حداد '), [const CustomerId(2)], reason: 'trimmed');
      expect(await ids('0955111222'), [const CustomerId(3)]);
      expect(await ids('جامعة دمشق'), [const CustomerId(3)]);
      expect(await ids('لا يوجد'), isEmpty);

      final first = (await repo.list()).dataOrNull!;
      expect(first.customers, hasLength(3));
      expect(first.hasMore, isTrue);
      final last = (await repo.list(page: 3)).dataOrNull!;
      expect(last.customers, hasLength(fakeCustomers.length - 6));
      expect(last.hasMore, isFalse);
    });

    test('a worker adds and edits a customer', () async {
      final repo = create(worker, 20).repo;
      final created = (await repo.create(draft())).dataOrNull!;
      expect(created.name, 'عيادة الأمل');
      expect(created.organization, 'عيادة الأمل');
      expect((await repo.get(created.id)).dataOrNull, created);

      final edited = (await repo.update(
        created.id,
        draft(name: 'عيادة الأمل الجديدة'),
      )).dataOrNull!;
      expect(edited.name, 'عيادة الأمل الجديدة');
      expect(edited.id, created.id);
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

    test('a worker cannot change a credit limit or delete', () async {
      final admin = create(worker, 20).admin;
      expect(
        typeOf(
          await admin.setCreditLimit(const CustomerId(1), const CreditLimit()),
        ),
        ApiErrorType.permission,
      );
      expect(
        typeOf(await admin.delete(const CustomerId(1))),
        ApiErrorType.permission,
      );
    });

    test('an invalid credit limit is a validation error, never sent', () async {
      final h = create(admin, 20);
      final before = h.requestCount();
      final result = await h.admin.setCreditLimit(
        const CustomerId(1),
        const CreditLimit(usd: Money.usdCents(-5)),
      );
      expect(typeOf(result), ApiErrorType.validation);
      expect(result.errorOrNull!.errorsFor(CreditLimit.usdField), [
        CreditLimitError.negative,
      ]);
      expect(h.requestCount(), before, reason: 'no server call');
    });

    test('an admin changes a credit limit and deletes', () async {
      final h = create(admin, 20);
      final (:repo, admin: adminRepo, setOffline: _, requestCount: _) = h;
      const limit = CreditLimit(
        usd: Money.usdCents(20000),
        syp: Money.syp(750000),
      );
      final updated = (await adminRepo.setCreditLimit(
        const CustomerId(2),
        limit,
      )).dataOrNull!;
      expect(updated.creditLimit, limit);

      expect((await adminRepo.delete(const CustomerId(2))).isSuccess, isTrue);
      expect(
        typeOf(await repo.get(const CustomerId(2))),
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
