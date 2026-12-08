import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/network/api_exception.dart';
import 'package:dental_warehouse/core/network/run_api_call.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('returns Success with the value', () async {
    expect(await runApiCall(() async => 7), const Success<int>(7));
  });

  test('maps DioException and ApiException to Err', () async {
    final request = RequestOptions(path: '/x');
    expect(
      await runApiCall<int>(
        () => throw DioException(
          requestOptions: request,
          type: DioExceptionType.connectionError,
        ),
      ),
      const Err<int>(NetworkFailure()),
    );
    expect(
      await runApiCall<int>(() => throw const ApiException(NotFoundFailure())),
      const Err<int>(NotFoundFailure()),
    );
  });

  test('invalid payloads become UnknownFailure instead of crashing', () async {
    final bad = <Future<Object?> Function()>[
      () => throw const DtoValidationException('negative price'),
      () => throw const FormatException('bad json'),
      () async => <String, Object?>{'id': 'x'}['id']! as int,
    ];
    for (final call in bad) {
      final result = await runApiCall(call);
      expect(result.failureOrNull, isA<UnknownFailure>());
    }
    expect(
      const DtoValidationException('m').toString(),
      'DtoValidationException(m)',
    );
  });

  test('programmer errors are not swallowed', () {
    expect(
      runApiCall<int>(() => throw ArgumentError('bug')),
      throwsArgumentError,
    );
  });
}
