import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

void main() {
  Future<List<String>> run(FakeAdapter adapter) async {
    final lines = <String>[];
    final dio = RequestConfiguration.createDio(
      config: AppConfig.resolve(
        flavor: Flavor.dev,
        apiBaseUrl: 'https://api.example.com/api',
        useFakeData: false,
      ),
      tokens: InMemoryTokenService('secret-token-123'),
      log: lines.add,
      adapter: adapter,
    );
    try {
      await dio.post<Object?>(
        '/login',
        queryParameters: {'q': 'private-search'},
        data: {'phone': '0999', 'password': 'hunter2'},
      );
    } on DioException {
      // expected for the error case
    }
    return lines;
  }

  void expectNoSecrets(List<String> lines) {
    final all = lines.join('\n');
    for (final secret in [
      'secret-token-123',
      'Bearer',
      'hunter2',
      'password',
      '0999',
      'private-search',
      'user-token-from-body',
    ]) {
      expect(all, isNot(contains(secret)), reason: secret);
    }
  }

  test('logs method, path and status only', () async {
    final lines = await run(
      FakeAdapter(body: {'token': 'user-token-from-body'}),
    );
    expect(lines, hasLength(2));
    expect(lines.first, '-> POST /api/login');
    expect(lines.last, startsWith('<- 200 POST /api/login ('));
    expectNoSecrets(lines);
  });

  test('logs failures without bodies', () async {
    final lines = await run(
      FakeAdapter(status: 401, body: {'token': 'user-token-from-body'}),
    );
    expect(lines.last, startsWith('x  401 POST /api/login'));
    expectNoSecrets(lines);

    final offline = await run(
      FakeAdapter(error: DioExceptionType.connectionError),
    );
    expect(offline.last, startsWith('x  connectionError POST /api/login'));
  });
}
