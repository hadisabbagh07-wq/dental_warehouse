import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/business/validation/customer_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo_impl.dart';
import 'package:dental_warehouse/features/customers/web_services/customers_web_services.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_adapter.dart';
import 'fake_laravel_customers.dart';

CustomersRepoImpl _over(HttpClientAdapter adapter) => CustomersRepoImpl(
  CustomersWebServices(
    RequestConfiguration.createDio(
      config: AppConfig.resolve(
        flavor: Flavor.dev,
        apiBaseUrl: 'https://api.example.com',
        useFakeData: false,
      ),
      tokens: InMemoryTokenService('1|t'),
      adapter: adapter,
    ),
  ),
);

CustomerDraft _draftOf(Map<String, Object?> body) => CustomerDraft.validate(
  name: body['name']! as String,
  phone: body['phone']! as String,
  shopName: body['shop_name'] as String? ?? '',
  address: body['address'] as String? ?? '',
).valueOrNull!;

/// Wire details the shared contract does not see.
void main() {
  late FakeLaravelCustomers server;
  late CustomersRepoImpl repo;

  setUp(() {
    server = FakeLaravelCustomers(
      permissions: defaultPermissionsFor(Role.admin),
    );
    repo = _over(server);
  });

  test('list sends search and page; a blank search is left out', () async {
    await repo.list(query: '   ', page: 2);
    await repo.list(query: ' حداد ');
    expect(server.requests[0].uri.queryParameters, {'page': '2'});
    expect(server.requests[1].uri.queryParameters, {
      'search': 'حداد',
      'page': '1',
    });
  });

  test(
    'an edit is a PUT of the collection body, cleared fields as null',
    () async {
      final fixture = apiFixture('07_customers/update_customer__success_200');
      final body = fixture.requestBody! as Map<String, Object?>;
      await repo.update(const CustomerId(9), _draftOf(body));
      final sent = server.requests.single;
      expect(sent.method, 'PUT');
      expect(sent.path, '/customers/9');
      // The seller picks the price on each sale: the customer's own tier is
      // always `first`, whatever the server had.
      expect(sent.data, {...body, 'price_tier': 'first', 'notes': null});
      expect((sent.data as Map).containsKey('type'), isFalse);
    },
  );

  test('a new customer is sent with price_tier first and no type', () async {
    await repo.create(_draftOf({'name': 'ريم', 'phone': '0966123456'}));
    final sent = server.requests.single;
    expect(sent.method, 'POST');
    expect(sent.data, {
      'name': 'ريم',
      'price_tier': 'first',
      'shop_name': null,
      'phone': '0966123456',
      'address': null,
      'notes': null,
    });
  });

  test('the collection examples parse', () async {
    final list = (await _over(
      FakeAdapter(
        body: apiResponse('07_customers/list_customers__success_200'),
      ),
    ).list()).dataOrNull!;
    expect(list.items, isNotEmpty);
    expect(list.pagination.total, greaterThanOrEqualTo(list.items.length));

    final created =
        (await _over(
              FakeAdapter(
                status: 201,
                body: apiResponse(
                  '07_customers/create_customer_without_shop_student__success_201',
                ),
              ),
            ).create(_draftOf({'name': 'ريم سليمان', 'phone': '0966123456'})))
            .dataOrNull!;
    expect(created.shopName, isNull);

    final deleted = await _over(
      FakeAdapter(
        body: apiResponse('07_customers/delete_customer__success_200'),
      ),
    ).delete(const CustomerId(12));
    expect(deleted.isSuccess, isTrue);
  });

  test("the collection's worker 403 and 422 map to typed errors", () async {
    final forbidden =
        (await _over(
              FakeAdapter(
                status: 403,
                body: apiResponse(
                  '07_customers/update_customer__worker_not_allowed_403',
                ),
              ),
            ).update(
              const CustomerId(9),
              _draftOf({'name': 'x', 'phone': '0944000111'}),
            ))
            .errorOrNull!;
    expect(forbidden.type, ApiErrorType.permission);
    expect(forbidden.code, ApiCodes.forbidden);

    final invalid = (await _over(
      FakeAdapter(
        status: 422,
        body: apiResponse(
          '07_customers/create_customer_worker__invalid_role_422',
        ),
      ),
    ).create(_draftOf({'name': 'x', 'phone': '0944000111'}))).errorOrNull!;
    expect(invalid.type, ApiErrorType.validation);
    expect(invalid.fieldErrors.keys, ['price_tier']);
  });
}
