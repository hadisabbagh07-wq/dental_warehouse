import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/features/auth/auth_providers.dart';
import 'package:dental_warehouse/features/auth/data/api_auth_repository.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

ProviderContainer containerFor(AppConfig config) {
  final container = ProviderContainer(
    overrides: [appConfigProvider.overrideWithValue(config)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('USE_FAKE_DATA picks the fake repository for both roles', () {
    final c = containerFor(
      AppConfig.resolve(flavor: Flavor.dev, apiBaseUrl: '', useFakeData: true),
    );
    expect(c.read(authenticatorProvider), isA<FakeAuthRepository>());
    expect(c.read(sessionReaderProvider), same(c.read(authenticatorProvider)));
    expect(c.read(signInProvider), isNotNull);
    expect(c.read(signOutProvider), isNotNull);
    expect(c.read(restoreSessionProvider), isNotNull);
  });

  test('real data picks the API repository', () {
    final c = containerFor(
      AppConfig.resolve(
        flavor: Flavor.prod,
        apiBaseUrl: 'https://api.example.com',
        useFakeData: false,
      ),
    );
    expect(c.read(authRepositoryProvider), isA<ApiAuthRepository>());
  });
}
