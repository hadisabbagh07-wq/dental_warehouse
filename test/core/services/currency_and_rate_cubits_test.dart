import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/data/models/exchange_rate_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/exchange_rate/exchange_rate_cubit.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/fake_exchange_rate_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_caching_services.dart';

class _MockRateRepo extends Mock implements ExchangeRateRepo;

const _offline = ApiError(ApiErrorType.network);

void main() {
  group('CurrencyCubit', () {
    test('starts in SYP; an unknown stored value is ignored', () {
      expect(CurrencyCubit(FakeCachingServices()).state, Currency.syp);
      expect(
        CurrencyCubit(FakeCachingServices({KKeys.priceCurrency: 'eur'})).state,
        Currency.syp,
      );
    });

    test('remembers the choice on the device', () async {
      final store = FakeCachingServices();
      final cubit = CurrencyCubit(store);
      await cubit.select(Currency.usd);
      expect(cubit.state, Currency.usd);
      expect(store.values[KKeys.priceCurrency], 'usd');
      expect(CurrencyCubit(store).state, Currency.usd);
    });

    blocTest<CurrencyCubit, Currency>(
      'selecting the current currency emits nothing',
      build: () => CurrencyCubit(FakeCachingServices()),
      act: (c) => c.select(Currency.syp),
      expect: () => const <Currency>[],
    );
  });

  group('ExchangeRateCubit', () {
    blocTest<ExchangeRateCubit, ExchangeRateState>(
      'ensureLoaded loads once',
      build: () =>
          ExchangeRateCubit(FakeExchangeRateRepo(latency: Duration.zero)),
      act: (c) async {
        await c.ensureLoaded();
        await c.ensureLoaded();
      },
      expect: () => [
        const ExchangeRateState.loading(),
        isA<ExchangeRateReady>().having(
          (s) => s.rate?.sypPerUsd,
          'rate',
          13000,
        ),
      ],
    );

    blocTest<ExchangeRateCubit, ExchangeRateState>(
      'no rate at all: unavailable (prices fall back to USD)',
      build: () => ExchangeRateCubit(
        FakeExchangeRateRepo(latency: Duration.zero)..offline = true,
      ),
      act: (c) => c.load(),
      expect: () => [
        const ExchangeRateState.loading(),
        const ExchangeRateState.unavailable(_offline),
      ],
      verify: (c) => expect(c.state.rate, isNull),
    );

    test('a rate already shown is kept when a refresh fails', () async {
      final repo = _MockRateRepo();
      final model = ExchangeRateModel(
        rate: ExchangeRate(13000),
        updatedAt: DateTime.utc(2026, 12, 9),
      );
      when(repo.current).thenAnswer((_) async => Success(model));
      final cubit = ExchangeRateCubit(repo);
      addTearDown(cubit.close);
      await cubit.load();
      when(repo.current).thenAnswer((_) async => const Failure(_offline));
      await cubit.load();
      expect(cubit.state, ExchangeRateState.ready(model));
    });
  });
}
