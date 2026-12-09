import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo_impl.dart';
import 'package:dental_warehouse/features/customers/web_services/customers_web_services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_laravel_customers.dart';

/// Wire details the shared contract does not see.
void main() {
  late FakeLaravelCustomers server;
  late CustomersRepoImpl repo;

  setUp(() {
    server = FakeLaravelCustomers(
      permissions: defaultPermissionsFor(Role.admin),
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
    repo = CustomersRepoImpl(CustomersWebServices(dio));
  });

  test('list leaves out a blank query and sends the page', () async {
    await repo.list(query: '   ', page: 2);
    await repo.list(query: ' حداد ');
    expect(server.requests[0].queryParameters, {'page': 2});
    expect(server.requests[1].queryParameters, {'q': 'حداد', 'page': 1});
  });

  test('an edit sends cleared optional fields as null', () async {
    final draft = CustomerDraft.validate(
      name: 'عيادة الشفاء التخصصية',
      type: CustomerType.clinic,
      phone: '0944123456',
    ).valueOrNull!;
    final edited = (await repo.update(const CustomerId(1), draft)).dataOrNull!;
    final body = server.requests.single.data as Map<String, Object?>;
    expect(server.requests.single.method, 'PATCH');
    expect(server.requests.single.path, '/customers/1');
    expect(body, {
      'name': 'عيادة الشفاء التخصصية',
      'type': 'clinic',
      'phone': '0944123456',
      'phone2': null,
      'address': null,
      'organization': null,
      'notes': null,
    });
    expect(edited.phone2, isNull);
  });

  test('a credit limit is sent in minor units, null for no limit', () async {
    await repo.setCreditLimit(
      const CustomerId(2),
      const CreditLimit(syp: Money.syp(750000)),
    );
    expect(server.requests.single.path, '/customers/2/credit-limit');
    expect(server.requests.single.data, {'usd_cents': null, 'syp': 750000});
  });
}
