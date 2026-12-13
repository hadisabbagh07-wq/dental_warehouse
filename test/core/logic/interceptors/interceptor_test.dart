import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/logic/interceptors/interceptor.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

void main() {
  final config = AppConfig.resolve(
    flavor: Flavor.dev,
    apiBaseUrl: 'https://api.example.com',
    useFakeData: false,
  );

  Future<int> callsAfter401(
    String path, {
    String? token,
    Object? body = const {'message': 'x'},
  }) async {
    var calls = 0;
    final dio = RequestConfiguration.createDio(
      config: config,
      tokens: InMemoryTokenService(token),
      adapter: FakeAdapter(status: 401, body: body),
      onUnauthorized: () => calls++,
    );
    await expectLater(dio.get<void>(path), throwsA(isA<DioException>()));
    return calls;
  }

  test('a 401 on a normal authenticated call reports expiry', () async {
    expect(await callsAfter401('/customers', token: '1|t'), 1);
  });

  test('401 invalid_credentials is wrong credentials, not expiry', () async {
    Map<String, Object?> envelope(String code) => {
      'success': false,
      'code': 401,
      'message': 'm',
      'data': {'error_code': code},
    };
    expect(
      await callsAfter401(
        '/customers',
        token: '1|t',
        body: envelope('invalid_credentials'),
      ),
      0,
    );
    expect(
      await callsAfter401(
        '/customers',
        token: '1|t',
        body: envelope('unauthenticated'),
      ),
      1,
    );
  });

  test('session endpoints and anonymous calls are ignored', () async {
    expect(await callsAfter401('/auth/login', token: '1|t'), 0);
    expect(await callsAfter401('/auth/logout', token: '1|t'), 0);
    expect(await callsAfter401('/auth/me', token: '1|t'), 0);
    expect(await callsAfter401('/customers'), 0);
  });

  test('sends Accept-Language from the locale (Arabic by default)', () async {
    final adapter = FakeAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
      ..httpClientAdapter = adapter
      ..interceptors.add(AppInterceptor(InMemoryTokenService()));
    await dio.get<Object?>('/products');
    expect(adapter.lastRequest!.headers['Accept-Language'], 'ar');

    dio.interceptors
      ..clear()
      ..add(AppInterceptor(InMemoryTokenService(), locale: () => 'en'));
    await dio.get<Object?>('/products');
    expect(adapter.lastRequest!.headers['Accept-Language'], 'en');
  });

  test(
    'offline: fails fast with a connection error, no request sent',
    () async {
      final adapter = FakeAdapter();
      var online = false;
      final dio = RequestConfiguration.createDio(
        config: config,
        tokens: InMemoryTokenService('1|t'),
        adapter: adapter,
        isOnline: () async => online,
        retryBackoff: Duration.zero,
      );
      final error = await dio
          .get<Object?>('/customers')
          .then<DioException?>(
            (_) => null,
            onError: (Object e) => e as DioException,
          );
      expect(error?.type, DioExceptionType.connectionError);
      expect(adapter.calls, 0);

      online = true;
      await dio.get<Object?>('/customers');
      expect(adapter.calls, 1);
    },
  );

  test('SessionExpiry broadcasts to listeners', () async {
    final expiry = SessionExpiry();
    var heard = 0;
    expiry.events.listen((_) => heard++);
    expiry
      ..notify()
      ..notify();
    expect(heard, 2);
    await expiry.dispose();
  });
}
