import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/logic/interceptors/interceptor.dart';
import 'package:dental_warehouse/core/logic/interceptors/safe_log_interceptor.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

AppConfig _config(Flavor flavor) => AppConfig.resolve(
  flavor: flavor,
  apiBaseUrl: 'https://api.example.com/api',
  useFakeData: false,
);

void main() {
  test('sets base URL, JSON and Arabic headers', () async {
    final adapter = FakeAdapter();
    final dio = RequestConfiguration.createDio(
      config: _config(Flavor.prod),
      tokens: InMemoryTokenService(),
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
    final tokens = InMemoryTokenService();
    final dio = RequestConfiguration.createDio(
      config: _config(Flavor.prod),
      tokens: tokens,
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

  test('interceptor order: auth, retry, log (dev only)', () {
    final dev = RequestConfiguration.createDio(
      config: _config(Flavor.dev),
      tokens: InMemoryTokenService(),
      log: (_) {},
    );
    expect(dev.interceptors.whereType<AppInterceptor>(), hasLength(1));
    expect(dev.interceptors.whereType<SafeLogInterceptor>(), hasLength(1));
    expect(dev.interceptors.last, isA<SafeLogInterceptor>());

    final prod = RequestConfiguration.createDio(
      config: _config(Flavor.prod),
      tokens: InMemoryTokenService(),
      log: (_) {},
    );
    expect(prod.interceptors.whereType<SafeLogInterceptor>(), isEmpty);
  });

  test('a failed call reaches the caller as a mapped Failure', () async {
    final dio = RequestConfiguration.createDio(
      config: _config(Flavor.prod),
      tokens: InMemoryTokenService(),
      adapter: FakeAdapter(
        status: 422,
        body: {
          'success': false,
          'code': 422,
          'message': 'خطأ',
          'data': {
            'error_code': 'validation_failed',
            'errors': {
              'name': ['الاسم مطلوب'],
            },
          },
        },
      ),
    );
    final result = await ErrorHandler.guard(
      () => dio.post<Object?>('/products'),
    );
    expect(
      result,
      const Failure<Response<Object?>>(
        ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          message: 'خطأ',
          code: 'validation_failed',
          fieldErrors: {
            'name': ['الاسم مطلوب'],
          },
        ),
      ),
    );
  });

  group('retry', () {
    Dio dioWith(FakeAdapter adapter) => RequestConfiguration.createDio(
      config: _config(Flavor.prod),
      tokens: InMemoryTokenService(),
      adapter: adapter,
      retryBackoff: Duration.zero,
    );

    test('a GET that hits 5xx is retried and can recover', () async {
      final adapter = FakeAdapter(statuses: [503, 200]);
      final response = await dioWith(adapter).get<Object?>('/products');
      expect(response.statusCode, 200);
      expect(adapter.calls, 2);
    });

    test('a GET gives up after 2 retries (3 calls in total)', () async {
      final adapter = FakeAdapter(status: 500);
      final result = await ErrorHandler.guard(
        () => dioWith(adapter).get<Object?>('/products'),
      );
      expect(result.errorOrNull?.type, ApiErrorType.server);
      expect(result.errorOrNull?.statusCode, 500);
      expect(adapter.calls, 3);
    });

    test('timeouts and connection errors on GET are retried', () async {
      for (final type in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.connectionError,
      ]) {
        final adapter = FakeAdapter(error: type);
        await ErrorHandler.guard(
          () => dioWith(adapter).get<Object?>('/products'),
        );
        expect(adapter.calls, 3, reason: type.name);
      }
    });

    test('never retries a 4xx', () async {
      for (final status in [400, 401, 403, 404, 422]) {
        final adapter = FakeAdapter(status: status);
        await ErrorHandler.guard(
          () => dioWith(adapter).get<Object?>('/products'),
        );
        expect(adapter.calls, 1, reason: 'HTTP $status');
      }
    });

    test(
      'never retries a POST, PATCH or DELETE (no duplicate records)',
      () async {
        for (final method in ['POST', 'PATCH', 'PUT', 'DELETE']) {
          for (final adapter in [
            FakeAdapter(status: 503),
            FakeAdapter(error: DioExceptionType.connectionTimeout),
          ]) {
            await ErrorHandler.guard(
              () => dioWith(
                adapter,
              ).request<Object?>('/invoices', options: Options(method: method)),
            );
            expect(adapter.calls, 1, reason: method);
          }
        }
      },
    );

    test('isRetriable is the whole policy', () {
      DioException e(String method, DioExceptionType type, [int? status]) =>
          DioException(
            requestOptions: RequestOptions(path: '/x', method: method),
            type: type,
            response: status == null
                ? null
                : Response<Object?>(
                    requestOptions: RequestOptions(path: '/x'),
                    statusCode: status,
                  ),
          );
      expect(
        RetryInterceptor.isRetriable(e('get', DioExceptionType.sendTimeout)),
        isTrue,
      );
      expect(
        RetryInterceptor.isRetriable(
          e('GET', DioExceptionType.badResponse, 599),
        ),
        isTrue,
      );
      expect(
        RetryInterceptor.isRetriable(
          e('GET', DioExceptionType.badResponse, 600),
        ),
        isFalse,
      );
      expect(
        RetryInterceptor.isRetriable(e('GET', DioExceptionType.cancel)),
        isFalse,
      );
      expect(
        RetryInterceptor.isRetriable(e('POST', DioExceptionType.sendTimeout)),
        isFalse,
      );
    });

    group('a POST with an Idempotency-Key', () {
      Future<FakeAdapter> post(
        FakeAdapter adapter, {
        Map<String, Object?> headers = const {'Idempotency-Key': 'k-1'},
      }) async {
        await ErrorHandler.guard(
          () => dioWith(adapter).post<Object?>(
            '/sales-invoices',
            options: Options(headers: headers),
          ),
        );
        return adapter;
      }

      // ADR-0005: the backend does not honour the key yet, so a retry could
      // duplicate a money record.
      test(
        'is never retried, even on timeouts and connection errors',
        () async {
          for (final type in [
            DioExceptionType.connectionTimeout,
            DioExceptionType.sendTimeout,
            DioExceptionType.receiveTimeout,
            DioExceptionType.connectionError,
          ]) {
            final adapter = await post(FakeAdapter(error: type));
            expect(adapter.calls, 1, reason: type.name);
          }
        },
      );

      test('any spelling of the header still means no retry', () async {
        final adapter = await post(
          FakeAdapter(error: DioExceptionType.connectionError),
          headers: const {'idempotency-key': 'k-1'},
        );
        expect(adapter.calls, 1);
      });

      test('is never retried on 5xx or 4xx', () async {
        for (final status in [500, 503, 409, 422]) {
          final adapter = await post(FakeAdapter(status: status));
          expect(adapter.calls, 1, reason: 'HTTP $status');
        }
      });

      test('a blank key does not count', () async {
        final adapter = await post(
          FakeAdapter(error: DioExceptionType.connectionError),
          headers: const {'Idempotency-Key': ''},
        );
        expect(adapter.calls, 1);
      });

      test('a PATCH with a key is still never retried', () async {
        final adapter = FakeAdapter(error: DioExceptionType.connectionError);
        await ErrorHandler.guard(
          () => dioWith(adapter).patch<Object?>(
            '/sales-invoices/1',
            options: Options(headers: const {'Idempotency-Key': 'k-1'}),
          ),
        );
        expect(adapter.calls, 1);
      });
    });

    test('waits backoff, then twice the backoff', () async {
      final waits = <Duration>[];
      final adapter = FakeAdapter(status: 503);
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
        ..httpClientAdapter = adapter;
      dio.interceptors.add(
        RetryInterceptor(
          dio,
          backoff: const Duration(milliseconds: 100),
          wait: (d) async => waits.add(d),
        ),
      );
      await expectLater(
        dio.get<Object?>('/products'),
        throwsA(isA<DioException>()),
      );
      expect(waits, const [
        Duration(milliseconds: 100),
        Duration(milliseconds: 200),
      ]);
      expect(adapter.calls, 3);
    });
  });
}
