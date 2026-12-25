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

  Map<String, Object?> envelope(int status, String code) => {
    'success': false,
    'code': status,
    'message': 'm',
    'data': {'error_code': code},
  };

  Future<List<SessionEnd>> endsAfter(
    String path, {
    int status = 401,
    String? token,
    Object? body = const {'message': 'x'},
  }) async {
    final ends = <SessionEnd>[];
    final dio = RequestConfiguration.createDio(
      config: config,
      tokens: InMemoryTokenService(token),
      adapter: FakeAdapter(status: status, body: body),
      onSessionEnded: ends.add,
    );
    await expectLater(dio.get<void>(path), throwsA(isA<DioException>()));
    return ends;
  }

  test('a 401 on a normal authenticated call reports expiry', () async {
    expect(await endsAfter('/customers', token: '1|t'), [SessionEnd.expired]);
  });

  test('401 invalid_credentials is wrong credentials, not expiry', () async {
    expect(
      await endsAfter(
        '/customers',
        token: '1|t',
        body: envelope(401, 'invalid_credentials'),
      ),
      isEmpty,
    );
    expect(
      await endsAfter(
        '/customers',
        token: '1|t',
        body: envelope(401, 'unauthenticated'),
      ),
      [SessionEnd.expired],
    );
  });

  test('403 account_disabled ends the session; other 403s do not', () async {
    expect(
      await endsAfter(
        '/customers',
        status: 403,
        token: '1|t',
        body: envelope(403, 'account_disabled'),
      ),
      [SessionEnd.accountDisabled],
    );
    for (final body in [envelope(403, 'forbidden'), null, 'text']) {
      expect(
        await endsAfter('/customers', status: 403, token: '1|t', body: body),
        isEmpty,
        reason: '$body',
      );
    }
  });

  test('session endpoints and anonymous calls are ignored', () async {
    final disabled = envelope(403, 'account_disabled');
    for (final path in ['/auth/login', '/auth/logout', '/auth/me']) {
      expect(await endsAfter(path, token: '1|t'), isEmpty);
      expect(
        await endsAfter(path, status: 403, token: '1|t', body: disabled),
        isEmpty,
      );
    }
    expect(await endsAfter('/customers'), isEmpty);
    expect(await endsAfter('/customers', status: 403, body: disabled), isEmpty);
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
    final heard = <SessionEnd>[];
    expiry.events.listen(heard.add);
    expiry
      ..notify(SessionEnd.expired)
      ..notify(SessionEnd.accountDisabled);
    expect(heard, SessionEnd.values);
    await expiry.dispose();
  });
}
