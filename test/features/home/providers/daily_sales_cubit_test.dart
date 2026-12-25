import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/home/providers/daily_sales/daily_sales_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/daily_sales_fakes.dart';

const _offline = ApiError(ApiErrorType.network);
const _down = ApiError(ApiErrorType.server, statusCode: 500);

void main() {
  final report = dailySalesExample(admin: true);
  final later = dailySalesExample(admin: false);
  late ScriptedDailySalesRepo repo;

  setUp(() => repo = ScriptedDailySalesRepo(Success(report)));

  DailySalesCubit build() => DailySalesCubit(repo);

  test('starts loading', () {
    expect(build().state, const DailySalesState.loading());
  });

  blocTest<DailySalesCubit, DailySalesState>(
    'shows the report',
    build: build,
    act: (cubit) => cubit.load(),
    expect: () => [DailySalesState.success(report)],
  );

  blocTest<DailySalesCubit, DailySalesState>(
    'no invoices today is empty, not a zero total',
    setUp: () => repo.result = Success(noSales(admin: true)),
    build: build,
    act: (cubit) => cubit.load(),
    expect: () => const [DailySalesState.empty()],
  );

  blocTest<DailySalesCubit, DailySalesState>(
    'a failed first load, then a retry through loading',
    setUp: () => repo.result = const Failure(_offline),
    build: build,
    act: (cubit) async {
      await cubit.load();
      repo.result = Success(report);
      await cubit.load();
    },
    expect: () => [
      const DailySalesState.failure(_offline),
      const DailySalesState.loading(),
      DailySalesState.success(report),
    ],
  );

  blocTest<DailySalesCubit, DailySalesState>(
    'a reload keeps the figures until the new ones arrive',
    build: build,
    act: (cubit) async {
      await cubit.load();
      repo.result = Success(later);
      await cubit.load();
    },
    expect: () => [
      DailySalesState.success(report),
      DailySalesState.success(later),
    ],
  );

  blocTest<DailySalesCubit, DailySalesState>(
    'a failed reload keeps the figures and says why; the next one clears it',
    build: build,
    act: (cubit) async {
      await cubit.load();
      repo.result = const Failure(_down);
      await cubit.load();
      repo.result = Success(report);
      await cubit.load();
    },
    expect: () => [
      DailySalesState.success(report),
      DailySalesState.success(report, staleError: _down),
      DailySalesState.success(report),
    ],
  );

  blocTest<DailySalesCubit, DailySalesState>(
    'a failed reload of an empty day stays empty',
    setUp: () => repo.result = Success(noSales(admin: false)),
    build: build,
    act: (cubit) async {
      await cubit.load();
      repo.result = const Failure(_offline);
      await cubit.load();
    },
    expect: () => const [
      DailySalesState.empty(),
      DailySalesState.empty(staleError: _offline),
    ],
  );

  blocTest<DailySalesCubit, DailySalesState>(
    'only the newest answer counts',
    build: build,
    act: (cubit) async {
      final slow = repo.gate = Completer<void>();
      final first = cubit.load();
      repo
        ..gate = null
        ..result = Success(later);
      await cubit.load();
      slow.complete();
      await first;
    },
    expect: () => [DailySalesState.success(later)],
  );
}
