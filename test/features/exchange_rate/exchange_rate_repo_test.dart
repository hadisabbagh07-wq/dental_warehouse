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

import '../../helpers/fake_caching_services.dart';
import '../products/repo/products_repo_contract_test.dart' show dioFor;

final class _RateServer implements HttpClientAdapter {
  Object body = {'syp_per_usd': 13000, 'updated_at': '2026-12-09T08:00:00Z'};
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
    expect(options.path, '/exchange-rate');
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
    test('rejects a rate that is not positive or a bad date', () {
      for (final json in [
        {'syp_per_usd': 0, 'updated_at': '2026-12-09T08:00:00Z'},
        {'syp_per_usd': 13000, 'updated_at': 'yesterday'},
      ]) {
        expect(
          () => ExchangeRateResponseModel.fromJson(json).toModel(),
          throwsA(isA<InvalidDataException>()),
        );
      }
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
      expect(online.rate.sypPerUsd, 13000);
      expect(online.updatedAt, DateTime.utc(2026, 12, 9, 8));
      expect(online.cachedAt, isNull);

      server.offline = true;
      final offline = (await repo.current()).dataOrNull!;
      expect(offline.rate.sypPerUsd, 13000);
      expect(offline.cachedAt, savedAt);
    });

    test('offline with nothing saved is a network error', () async {
      server.offline = true;
      expect((await repo.current()).errorOrNull?.type, ApiErrorType.network);
      store.values[KKeys.exchangeRate] = 'garbage';
      expect((await repo.current()).errorOrNull?.type, ApiErrorType.network);
    });

    test('a zero rate from the server is an error, never used', () async {
      server.body = {'syp_per_usd': 0, 'updated_at': '2026-12-09T08:00:00Z'};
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
