import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/network/api_exception.dart';
import 'package:dental_warehouse/core/network/dio_error_mapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

final _request = RequestOptions(path: '/products');

DioException _status(int code, [Object? data]) => DioException(
  requestOptions: _request,
  type: DioExceptionType.badResponse,
  response: Response<Object?>(
    requestOptions: _request,
    statusCode: code,
    data: data,
  ),
);

DioException _type(DioExceptionType type) =>
    DioException(requestOptions: _request, type: type);

void main() {
  test('HTTP statuses map to the matching failure', () {
    expect(mapDioException(_status(401)), const UnauthorizedFailure());
    expect(mapDioException(_status(403)), const PermissionFailure());
    expect(mapDioException(_status(404)), const NotFoundFailure());
    expect(
      mapDioException(_status(500)),
      const NetworkFailure(NetworkFailureKind.server),
    );
    expect(
      mapDioException(_status(503)),
      const NetworkFailure(NetworkFailureKind.server),
    );
    expect(mapDioException(_status(418)), const UnknownFailure('HTTP 418'));
  });

  test('422 reads Laravel validation errors', () {
    final failure = mapDioException(
      _status(422, {
        'message': 'البيانات غير صالحة',
        'errors': {
          'price_usd_cents': ['السعر أقل من سعر التكلفة'],
          'qty': 'الكمية مطلوبة',
          'ignored': 5,
          'empty': <Object?>[],
        },
      }),
    );
    expect(
      failure,
      const ValidationFailure(
        message: 'البيانات غير صالحة',
        fieldErrors: {
          'price_usd_cents': ['السعر أقل من سعر التكلفة'],
          'qty': ['الكمية مطلوبة'],
        },
      ),
    );
  });

  test('422 with a malformed body does not crash', () {
    expect(mapDioException(_status(422, 'oops')), const ValidationFailure());
    expect(
      mapDioException(_status(422, {'message': '', 'errors': 'x'})),
      const ValidationFailure(),
    );
    expect(
      mapDioException(
        _status(422, {
          'errors': {
            1: ['x'],
          },
        }),
      ),
      const ValidationFailure(),
    );
  });

  test('timeouts, offline and other errors', () {
    for (final t in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.transformTimeout,
    ]) {
      expect(
        mapDioException(_type(t)),
        const NetworkFailure(NetworkFailureKind.timeout),
      );
    }
    expect(
      mapDioException(_type(DioExceptionType.connectionError)),
      const NetworkFailure(),
    );
    expect(
      mapDioException(_type(DioExceptionType.cancel)),
      const UnknownFailure('cancel'),
    );
    expect(
      mapDioException(_type(DioExceptionType.badCertificate)),
      const UnknownFailure('badCertificate'),
    );
    expect(
      mapDioException(_type(DioExceptionType.unknown)),
      const UnknownFailure('unknown'),
    );
  });

  test('an already mapped ApiException wins', () {
    final e = DioException(
      requestOptions: _request,
      error: const ApiException(PermissionFailure()),
    );
    expect(mapDioException(e), const PermissionFailure());
    expect(
      const ApiException(PermissionFailure()).toString(),
      'ApiException(PermissionFailure())',
    );
  });
}
