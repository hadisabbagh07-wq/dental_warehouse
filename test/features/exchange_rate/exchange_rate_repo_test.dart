import 'dart:convert';
import 'dart:typed_data';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/exchange_rate/data/models/exchange_rate_response_model.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo_impl.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/fake_exchange_rate_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/web_services/exchange_rate_web_services.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/dio_for.dart';
import '../../helpers/fake_caching_services.dart';

const _current = '02_exchange_rate/current_rate__success_200';

final class _RateServer implements HttpClientAdapter {
  /// Laravel's answer, from the Postman collection.
  Object body = apiResponse(_current);
  bool offline = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    expect(options.method, apiFixture(_current).method);
    expect(options.path, apiFixture(_current).path);
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('ExchangeRateResponseModel', () {
    test('parses the collection example', () {
      final model = ExchangeRateResponseModel.fromJson(
        apiData(_current)! as Map<String, Object?>,
      );
      expect(model.usdToSyp, 150);
      expect(model.currency, 'SYP');
      expect(model.toModel().rate.sypPerUsd, 150);
    });

    test('rejects a rate that is not positive', () {
      expect(
        () => const ExchangeRateResponseModel(usdToSyp: 0).toModel(),
        throwsA(isA<InvalidDataException>()),
      );
    });
  });

  group('ExchangeRateRepoImpl', () {
    late _RateServer server;
    late FakeCachingServices store;
    late ExchangeRateRepoImpl repo;
    final savedAt = DateTime.utc(2026, 12, 9, 9);

    setUp(() {
      server = _RateServer();
      store = FakeCachingServices();
      repo = ExchangeRateRepoImpl(
        ExchangeRateWebServices(dioFor(server)),
        store,
        clock: () => savedAt,
      );
    });

    test('reads the rate and keeps it for offline use', () async {
      final online = (await repo.current()).dataOrNull!;
      expect(online.rate.sypPerUsd, 150);
      expect(online.cachedAt, isNull);

      server.offline = true;
      final offline = (await repo.current()).dataOrNull!;
      expect(offline.rate.sypPerUsd, 150);
      expect(offline.cachedAt, savedAt);
    });

    test('offline with nothing saved is a network error', () async {
      server.offline = true;
      expect((await repo.current()).errorOrNull?.type, ApiErrorType.network);
      store.values[KKeys.exchangeRate] = 'garbage';
      expect((await repo.current()).errorOrNull?.type, ApiErrorType.network);
    });

    test('a zero rate from the server is an error, never used', () async {
      server.body = {
        'success': true,
        'code': 200,
        'message': '',
        'data': {'usd_to_syp': 0, 'currency': 'SYP'},
      };
      expect((await repo.current()).errorOrNull?.type, ApiErrorType.unknown);
      expect(store.values, isEmpty);
    });
  });

  test('FakeExchangeRateRepo: 13,000 SYP per USD; offline switch', () async {
    final fake = FakeExchangeRateRepo(latency: Duration.zero);
    expect((await fake.current()).dataOrNull!.rate.sypPerUsd, 13000);
    fake.offline = true;
    expect((await fake.current()).errorOrNull?.type, ApiErrorType.network);
  });
}
