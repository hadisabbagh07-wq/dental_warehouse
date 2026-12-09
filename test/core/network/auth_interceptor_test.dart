import 'package:dental_warehouse/app/env.dart';
import 'package:dental_warehouse/core/network/dio_client.dart';
import 'package:dental_warehouse/core/network/session_expiry.dart';
import 'package:dental_warehouse/core/network/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_adapter.dart';

void main() {
  final config = AppConfig.resolve(
    flavor: Flavor.dev,
    apiBaseUrl: 'https://api.example.com',
    useFakeData: false,
  );

  Future<int> callsAfter401(String path, {String? token}) async {
    var calls = 0;
    final dio = createDioClient(
      config: config,
      tokenStore: InMemoryTokenStore(token),
      adapter: FakeAdapter(status: 401, body: const {'message': 'x'}),
      onUnauthorized: () => calls++,
    );
    await expectLater(dio.get<void>(path), throwsA(isA<DioException>()));
    return calls;
  }

  test('a 401 on a normal authenticated call reports expiry', () async {
    expect(await callsAfter401('/customers', token: '1|t'), 1);
  });

  test('session endpoints and anonymous calls are ignored', () async {
    expect(await callsAfter401('/auth/login', token: '1|t'), 0);
    expect(await callsAfter401('/auth/logout', token: '1|t'), 0);
    expect(await callsAfter401('/auth/me', token: '1|t'), 0);
    expect(await callsAfter401('/customers'), 0);
  });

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
