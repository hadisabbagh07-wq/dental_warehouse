import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/network/network_providers.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/auth_providers.dart';
import 'package:dental_warehouse/features/auth/data/fake_auth_repository.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../../../helpers/test_app.dart';

/// A fake backend for auth screens and controllers, with no latency.
final class AuthHarness {
  new({String? token}) : tokens = InMemoryTokenService(token) {
    repo = FakeAuthRepository(tokens: tokens, latency: Duration.zero);
  }

  final InMemoryTokenService tokens;
  late final FakeAuthRepository repo;

  List<Override> get overrides => [
    tokenStoreProvider.overrideWithValue(tokens),
    authRepositoryProvider.overrideWithValue(repo),
  ];

  static AppConfig devConfig({bool fake = true}) => fake
      ? fakeConfig()
      : AppConfig.resolve(
          flavor: Flavor.dev,
          apiBaseUrl: 'https://api.example.com',
          useFakeData: false,
        );
}

Override authRepositoryOverride(FakeAuthRepository repo) =>
    authRepositoryProvider.overrideWithValue(repo);
