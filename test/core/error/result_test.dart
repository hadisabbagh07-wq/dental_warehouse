import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:flutter_test/flutter_test.dart';

String describe(Result<int> result) => switch (result) {
  Success(:final value) => 'ok $value',
  Err(:final failure) => 'failed $failure',
};

void main() {
  const ok = Success<int>(42);
  const err = Err<int>(NotFoundFailure());

  test('exhaustive switch reaches both cases', () {
    expect(describe(ok), 'ok 42');
    expect(describe(err), 'failed NotFoundFailure()');
  });

  test('accessors', () {
    expect(ok.isSuccess, isTrue);
    expect(ok.valueOrNull, 42);
    expect(ok.failureOrNull, isNull);
    expect(err.isSuccess, isFalse);
    expect(err.valueOrNull, isNull);
    expect(err.failureOrNull, const NotFoundFailure());
  });

  test('fold and map', () {
    expect(ok.fold((v) => v + 1, (_) => -1), 43);
    expect(err.fold((v) => v + 1, (_) => -1), -1);
    expect(ok.map((v) => '$v'), const Success<String>('42'));
    expect(err.map((v) => '$v'), const Err<String>(NotFoundFailure()));
  });

  test('value equality and toString', () {
    expect(const Success<int>(1), const Success<int>(1));
    expect(const Success<int>(1).hashCode, const Success<int>(1).hashCode);
    expect(const Success<int>(1), isNot(const Success<int>(2)));
    expect(err, const Err<int>(NotFoundFailure()));
    expect(err.hashCode, const Err<int>(NotFoundFailure()).hashCode);
    expect(ok.toString(), 'Success(42)');
    expect(err.toString(), 'Err(NotFoundFailure())');
  });
}
