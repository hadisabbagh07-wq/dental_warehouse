import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role.dart';
import 'package:dental_warehouse/core/logic/business/permissions/role_permissions.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo_impl.dart';
import 'package:dental_warehouse/features/invoices/web_services/invoices_web_services.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';
import 'fake_laravel_invoices.dart';
import 'invoices_repo_contract_test.dart' show composite, fakeServer, sale;

/// Wire details the shared contract does not see.
void main() {
  Dio dioWith(HttpClientAdapter adapter) => RequestConfiguration.createDio(
    config: AppConfig.resolve(
      flavor: Flavor.dev,
      apiBaseUrl: 'https://api.example.com',
      useFakeData: false,
    ),
    tokens: InMemoryTokenService('1|t'),
    adapter: adapter,
    retryBackoff: Duration.zero,
  );

  late FakeLaravelInvoices server;
  late InvoicesRepoImpl repo;
  late FakeProductsRepo catalog;

  setUp(() {
    final f = fakeServer(defaultPermissionsFor(Role.worker));
    catalog = f.catalog;
    server = FakeLaravelInvoices(f.server);
    repo = InvoicesRepoImpl(InvoicesWebServices(dioWith(server)));
  });

  test('create sends the key header and the documented body', () async {
    await repo.createSale(
      sale(
        customer: const CustomerId(2),
        payment: const PaymentPlan.partial(Money.syp(500000)),
      ),
      idempotencyKey: '3f2a',
    );
    final request = server.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/sales-invoices');
    expect(request.headers['Idempotency-Key'], '3f2a');
    expect(request.data, {
      'customer_id': 2,
      'currency': 'SYP',
      'price_tier': 'retail',
      'exchange_rate': 13000,
      'payment': {'type': 'partial', 'paid_minor': 500000},
      'lines': [
        {
          'product_id': 1,
          'quantity': 2,
          'unit_price_minor': 585000,
          'base_price_minor': 585000,
        },
      ],
    });
  });

  test('a cash sale sends customer_id null and no paid amount', () async {
    await repo.createSale(sale(), idempotencyKey: 'k');
    final body = server.requests.single.data as Map<String, Object?>;
    expect(body.containsKey('customer_id'), isTrue);
    expect(body['customer_id'], isNull);
    expect(body['payment'], {'type': 'cash'});
  });

  // ADR-0005: the backend does not honour Idempotency-Key yet, so a lost
  // answer is reported, never retried (a retry could save a second sale).
  test('an answer lost after the server saved is not retried', () async {
    server.dropNextAnswer = true;
    final saved = await repo.createSale(sale(), idempotencyKey: 'k-lost');
    expect(saved.errorOrNull?.type, ApiErrorType.timeout);
    expect(server.requests, hasLength(1));
    expect(catalog.peek(composite)!.stockQuantity, 38);
  });

  test('a 422 is never retried', () async {
    await repo.createSale(
      sale(payment: const PaymentPlan.credit()),
      idempotencyKey: 'k',
    );
    expect(server.requests, hasLength(1));
  });

  test('credit status asks for one currency', () async {
    await repo.creditStatus(const CustomerId(2), Currency.syp);
    final request = server.requests.single;
    expect(request.method, 'GET');
    expect(request.path, '/customers/2/credit-status');
    expect(request.queryParameters, {'currency': 'SYP'});
  });

  test('a sale that does not add up is invalid data, never a crash', () async {
    final bad = InvoicesRepoImpl(
      InvoicesWebServices(
        dioWith(
          FakeAdapter(
            status: 201,
            body: {
              'data': {
                'id': 1,
                'number': 'S-1',
                'created_at': '2026-12-09T10:00:00Z',
                'currency': 'SYP',
                'price_tier': 'retail',
                'exchange_rate': 13000,
                'payment_type': 'cash',
                'total_minor': 100,
                'paid_minor': 100,
                'debt_added_minor': 0,
                'lines': [
                  {
                    'product_id': 1,
                    'name': 'x',
                    'unit': 'u',
                    'quantity': 1,
                    'unit_price_minor': 90,
                    'base_price_minor': 90,
                    'total_minor': 90,
                  },
                ],
              },
            },
          ),
        ),
      ),
    );
    expect(
      (await bad.createSale(sale(), idempotencyKey: 'k')).errorOrNull?.type,
      ApiErrorType.unknown,
    );
  });

  test('credit status in another currency is invalid data', () async {
    final bad = InvoicesRepoImpl(
      InvoicesWebServices(
        dioWith(FakeAdapter(body: {'currency': 'USD', 'has_limit': false})),
      ),
    );
    expect(
      (await bad.creditStatus(
        const CustomerId(2),
        Currency.syp,
      )).errorOrNull?.type,
      ApiErrorType.unknown,
    );
  });
}
