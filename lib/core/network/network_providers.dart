import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'network_providers.g.dart';

// Temporary Riverpod bridge (Phase 2.5): `bootstrap` overrides these with
// the get_it instances from `setupDI()`, so the app has one token service,
// one session-expiry signal and one Dio. The defaults below serve tests
// that still use Riverpod. Deleted in PR 14.

@Riverpod(keepAlive: true)
TokenService tokenStore(Ref ref) {
  final config = ref.watch(appConfigProvider);
  return config.useFakeData ? InMemoryTokenService() : SecureTokenService();
}

@Riverpod(keepAlive: true)
SessionExpiry sessionExpiry(Ref ref) {
  final expiry = SessionExpiry();
  ref.onDispose(expiry.dispose);
  return expiry;
}

@Riverpod(keepAlive: true)
Dio dio(Ref ref) {
  final dio = RequestConfiguration.createDio(
    config: ref.watch(appConfigProvider),
    tokens: ref.watch(tokenStoreProvider),
    log: kDebugMode ? debugPrint : null,
    onUnauthorized: ref.watch(sessionExpiryProvider).notify,
  );
  ref.onDispose(dio.close);
  return dio;
}
