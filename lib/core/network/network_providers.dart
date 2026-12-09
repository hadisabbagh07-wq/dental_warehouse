import 'package:dental_warehouse/app/app_config_provider.dart';
import 'package:dental_warehouse/core/network/dio_client.dart';
import 'package:dental_warehouse/core/network/session_expiry.dart';
import 'package:dental_warehouse/core/network/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'network_providers.g.dart';

@Riverpod(keepAlive: true)
TokenStore tokenStore(Ref ref) {
  final config = ref.watch(appConfigProvider);
  return config.useFakeData ? InMemoryTokenStore() : SecureTokenStore();
}

@Riverpod(keepAlive: true)
Dio dio(Ref ref) {
  final dio = createDioClient(
    config: ref.watch(appConfigProvider),
    tokenStore: ref.watch(tokenStoreProvider),
    log: kDebugMode ? debugPrint : null,
    onUnauthorized: ref.watch(sessionExpiryProvider).notify,
  );
  ref.onDispose(dio.close);
  return dio;
}
