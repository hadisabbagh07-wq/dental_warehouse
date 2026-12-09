import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig.resolve', () {
    test('dev with fake data needs no base URL', () {
      final config = AppConfig.resolve(
        flavor: Flavor.dev,
        apiBaseUrl: '',
        useFakeData: true,
      );
      expect(config.useFakeData, isTrue);
      expect(config.apiBaseUrl, isEmpty);
      expect(config.isDev, isTrue);
    });

    test('real data without a base URL fails at start-up', () {
      expect(
        () => AppConfig.resolve(
          flavor: Flavor.prod,
          apiBaseUrl: '  ',
          useFakeData: false,
        ),
        throwsStateError,
      );
      expect(
        () => AppConfig.resolve(
          flavor: Flavor.dev,
          apiBaseUrl: '',
          useFakeData: false,
        ),
        throwsStateError,
      );
    });

    test('rejects a base URL that is not absolute http(s)', () {
      for (final url in ['api.example.com', 'ftp://example.com', 'https://']) {
        expect(
          () => AppConfig.resolve(
            flavor: Flavor.dev,
            apiBaseUrl: url,
            useFakeData: false,
          ),
          throwsStateError,
          reason: url,
        );
      }
    });

    test('prod requires https', () {
      expect(
        () => AppConfig.resolve(
          flavor: Flavor.prod,
          apiBaseUrl: 'http://api.example.com',
          useFakeData: false,
        ),
        throwsStateError,
      );
      final config = AppConfig.resolve(
        flavor: Flavor.prod,
        apiBaseUrl: ' https://api.example.com/api ',
        useFakeData: false,
      );
      expect(config.apiBaseUrl, 'https://api.example.com/api');
      expect(config.isDev, isFalse);
    });

    test('dev may use plain http for a local backend', () {
      final config = AppConfig.resolve(
        flavor: Flavor.dev,
        apiBaseUrl: 'http://10.0.2.2:8000/api',
        useFakeData: false,
      );
      expect(config.apiBaseUrl, 'http://10.0.2.2:8000/api');
    });
  });

  test('fromEnvironment defaults to fake data being off', () {
    // No --dart-define values are passed to tests, so real data is
    // requested without a URL and start-up must fail loudly.
    expect(() => AppConfig.fromEnvironment(Flavor.dev), throwsStateError);
  });
}
