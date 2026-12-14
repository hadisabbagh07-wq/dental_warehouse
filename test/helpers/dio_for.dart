import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dio/dio.dart';

/// The app's real Dio (interceptors, envelope errors) talking to [server],
/// a stand-in for Laravel in repo tests.
Dio dioFor(HttpClientAdapter server) => RequestConfiguration.createDio(
  config: AppConfig.resolve(
    flavor: Flavor.dev,
    apiBaseUrl: 'https://api.example.com',
    useFakeData: false,
  ),
  tokens: InMemoryTokenService('1|t'),
  adapter: server,
);
