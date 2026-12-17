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
  priceTier: PriceTier.values.byName(body['price_tier']! as String),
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

  test(
    'list sends search, price_tier and page; a blank search is left out',
    () async {
      await repo.list(query: '   ', page: 2);
      await repo.list(query: ' حداد ', priceTier: PriceTier.first);
      expect(server.requests[0].uri.queryParameters, {'page': '2'});
      expect(server.requests[1].uri.queryParameters, {
        'search': 'حداد',
        'price_tier': 'first',
        'page': '1',
      });
    },
  );

  test(
    'an edit is a PUT of the collection body, cleared fields as null',
    () async {
      final fixture = apiFixture('07_customers/update_customer__success_200');
      final body = fixture.requestBody! as Map<String, Object?>;
      await repo.update(const CustomerId(9), _draftOf(body));
      final sent = server.requests.single;
      expect(sent.method, 'PUT');
      expect(sent.path, '/customers/9');
      expect(sent.data, {...body, 'notes': null});
    },
  );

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
            ).create(
              _draftOf({
                'name': 'ريم سليمان',
                'price_tier': 'first',
                'phone': '0966123456',
              }),
            ))
            .dataOrNull!;
    expect(created.priceTier, PriceTier.first);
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
              _draftOf({
                'name': 'x',
                'price_tier': 'second',
                'phone': '0944000111',
              }),
            ))
            .errorOrNull!;
    expect(forbidden.type, ApiErrorType.permission);
    expect(forbidden.code, ApiCodes.forbidden);

    final invalid =
        (await _over(
              FakeAdapter(
                status: 422,
                body: apiResponse(
                  '07_customers/create_customer_worker__invalid_role_422',
                ),
              ),
            ).create(
              _draftOf({
                'name': 'x',
                'price_tier': 'second',
                'phone': '0944000111',
              }),
            ))
            .errorOrNull!;
    expect(invalid.type, ApiErrorType.validation);
    expect(invalid.fieldErrors.keys, [CustomerDraft.priceTierField]);
  });

  test('a bad price_tier is an unknown error, not a crash', () async {
    final row = {
      ...apiData('07_customers/show_customer__success_200')!
          as Map<String, Object?>,
      'price_tier': 'third',
    };
    final result = await _over(
      FakeAdapter(
        body: {'success': true, 'code': 200, 'message': '', 'data': row},
      ),
    ).get(const CustomerId(11));
    expect(result.errorOrNull?.type, ApiErrorType.unknown);
  });
}
