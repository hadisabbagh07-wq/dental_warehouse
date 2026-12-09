import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/network/network_providers.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/auth_providers.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:dental_warehouse/features/customers/customers_providers.dart';
import 'package:dental_warehouse/features/customers/data/api_customer_repository.dart';
import 'package:dental_warehouse/features/customers/domain/customer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the fake checks the signed-in user permissions', () async {
    final tokens = InMemoryTokenService();
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          AppConfig.resolve(
            flavor: Flavor.dev,
            apiBaseUrl: '',
            useFakeData: true,
          ),
        ),
        tokenStoreProvider.overrideWithValue(tokens),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(tokens: tokens, latency: Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);

    final delete = container.read(deleteCustomerProvider);
    expect(
      (await delete(const CustomerId(1))).failureOrNull,
      const PermissionFailure(),
      reason: 'signed out',
    );

    await container
        .read(signInProvider)
        .call(
          email: DemoAccounts.adminEmail,
          password: DemoAccounts.adminPassword,
        );
    expect((await delete(const CustomerId(1))).isSuccess, isTrue);

    expect(container.read(searchCustomersProvider), isNotNull);
    expect(container.read(addCustomerProvider), isNotNull);
    expect(container.read(editCustomerProvider), isNotNull);
    expect(container.read(setCreditLimitProvider), isNotNull);
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('real data picks the API repository', () {
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          AppConfig.resolve(
            flavor: Flavor.prod,
            apiBaseUrl: 'https://api.example.com',
            useFakeData: false,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(
      container.read(customerRepositoryProvider),
      isA<ApiCustomerRepository>(),
    );
  });
}
