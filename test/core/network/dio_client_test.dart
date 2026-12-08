import 'package:dental_warehouse/app/env.dart';
import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/network/dio_client.dart';
import 'package:dental_warehouse/core/network/interceptors/auth_interceptor.dart';
import 'package:dental_warehouse/core/network/interceptors/error_interceptor.dart';
import 'package:dental_warehouse/core/network/interceptors/safe_log_interceptor.dart';
import 'package:dental_warehouse/core/network/run_api_call.dart';
import 'package:dental_warehouse/core/network/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_adapter.dart';

AppConfig _config(Flavor flavor) => AppConfig.resolve(
  flavor: flavor,
  apiBaseUrl: 'https://api.example.com/api',
  useFakeData: false,
);

void main() {
  test('sets base URL, JSON and Arabic headers', () async {
    final adapter = FakeAdapter();
    final dio = createDioClient(
      config: _config(Flavor.prod),
      tokenStore: InMemoryTokenStore(),
      adapter: adapter,
    );
    await dio.get<Object?>('/products');
    final request = adapter.lastRequest!;
    expect(request.uri.toString(), 'https://api.example.com/api/products');
    expect(request.headers['Accept'], 'application/json');
    expect(request.headers['Accept-Language'], 'ar');
  });

  test('auth header only when a token is stored', () async {
    final adapter = FakeAdapter();
    final tokens = InMemoryTokenStore();
    final dio = createDioClient(
      config: _config(Flavor.prod),
      tokenStore: tokens,
      adapter: adapter,
    );
    await dio.get<Object?>('/me');
    expect(adapter.lastRequest!.headers.containsKey('Authorization'), isFalse);

    await tokens.write('');
    await dio.get<Object?>('/me');
    expect(adapter.lastRequest!.headers.containsKey('Authorization'), isFalse);

    await tokens.write('secret-token');
    await dio.get<Object?>('/me');
    expect(
      adapter.lastRequest!.headers['Authorization'],
      'Bearer secret-token',
    );
  });

  test('interceptor order: auth, log (dev only), error last', () {
    final dev = createDioClient(
      config: _config(Flavor.dev),
      tokenStore: InMemoryTokenStore(),
      log: (_) {},
    );
    expect(dev.interceptors.whereType<AuthInterceptor>(), hasLength(1));
    expect(dev.interceptors.whereType<SafeLogInterceptor>(), hasLength(1));
    expect(dev.interceptors.last, isA<ErrorInterceptor>());

    final prod = createDioClient(
      config: _config(Flavor.prod),
      tokenStore: InMemoryTokenStore(),
      log: (_) {},
    );
    expect(prod.interceptors.whereType<SafeLogInterceptor>(), isEmpty);
  });

  test('a failed call reaches the caller as a mapped Failure', () async {
    final dio = createDioClient(
      config: _config(Flavor.prod),
      tokenStore: InMemoryTokenStore(),
      adapter: FakeAdapter(
        status: 422,
        body: {
          'message': 'خطأ',
          'errors': {
            'name': ['الاسم مطلوب'],
          },
        },
      ),
    );
    final result = await runApiCall(() => dio.post<Object?>('/products'));
    expect(
      result,
      const Err<Object?>(
        ValidationFailure(
          message: 'خطأ',
          fieldErrors: {
            'name': ['الاسم مطلوب'],
          },
        ),
      ),
    );
  });
}
