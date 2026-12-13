import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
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

ApiErrorType _typeOf(DioException e) => ErrorHandler.handle(e).type;

void main() {
  group('handle', () {
    test('HTTP statuses map to typed errors with the status code', () {
      expect(
        ErrorHandler.handle(_status(401)),
        const ApiError(ApiErrorType.unauthorized, statusCode: 401),
      );
      expect(_typeOf(_status(403)), ApiErrorType.permission);
      expect(
        ErrorHandler.handle(_status(404)),
        const ApiError(ApiErrorType.notFound, statusCode: 404),
      );
      expect(
        ErrorHandler.handle(_status(500)),
        const ApiError(ApiErrorType.server, statusCode: 500),
      );
      expect(_typeOf(_status(503)), ApiErrorType.server);
      expect(
        ErrorHandler.handle(_status(418)),
        const ApiError(ApiErrorType.unknown, statusCode: 418),
      );
    });

    test('403 keeps the server message for the user', () {
      expect(
        ErrorHandler.handle(_status(403, {'message': 'غير مسموح'})).message,
        'غير مسموح',
      );
    });

    test('422 reads Laravel validation errors', () {
      expect(
        ErrorHandler.handle(
          _status(422, {
            'message': 'البيانات غير صالحة',
            'errors': {
              'price_usd_cents': ['السعر أقل من سعر التكلفة'],
              'qty': 'الكمية مطلوبة',
              'ignored': 5,
              'empty': <Object?>[],
            },
          }),
        ),
        const ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          message: 'البيانات غير صالحة',
          fieldErrors: {
            'price_usd_cents': ['السعر أقل من سعر التكلفة'],
            'qty': ['الكمية مطلوبة'],
          },
        ),
      );
    });

    test('422 with a malformed body does not crash', () {
      const empty = ApiError(ApiErrorType.validation, statusCode: 422);
      expect(ErrorHandler.handle(_status(422, 'oops')), empty);
      expect(
        ErrorHandler.handle(_status(422, {'message': '', 'errors': 'x'})),
        empty,
      );
      expect(
        ErrorHandler.handle(
          _status(422, {
            'errors': {
              1: ['x'],
            },
          }),
        ),
        empty,
      );
    });

    test('422 reads our machine codes next to the messages', () {
      expect(
        ErrorHandler.handle(
          _status(422, {
            'message': 'تعذّر حفظ الفاتورة',
            'code': 'invalid_lines',
            'errors': {
              'lines.1.quantity': ['الكمية أكبر من المتوفر'],
            },
            'error_codes': {
              'lines.1.quantity': 'insufficient_stock',
              'lines.2.unit_price': 'below_cost',
              'bad': 3,
              'blank': '',
              4: 'x',
            },
          }),
        ),
        const ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          message: 'تعذّر حفظ الفاتورة',
          code: 'invalid_lines',
          fieldErrors: {
            'lines.1.quantity': ['الكمية أكبر من المتوفر'],
          },
          fieldCodes: {
            'lines.1.quantity': 'insufficient_stock',
            'lines.2.unit_price': 'below_cost',
          },
        ),
      );
      expect(
        ErrorHandler.handle(_status(422, {'code': '', 'error_codes': 'x'})),
        const ApiError(ApiErrorType.validation, statusCode: 422),
      );
    });

    test('409 is a conflict with its code and message', () {
      expect(
        ErrorHandler.handle(
          _status(409, {'message': 'تغيّر سعر الصرف', 'code': 'rate_changed'}),
        ),
        const ApiError(
          ApiErrorType.conflict,
          statusCode: 409,
          message: 'تغيّر سعر الصرف',
          code: 'rate_changed',
        ),
      );
      expect(
        ErrorHandler.handle(_status(409, 'oops')),
        const ApiError(ApiErrorType.conflict, statusCode: 409),
      );
    });

    test('timeouts, offline and other errors', () {
      for (final t in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.transformTimeout,
      ]) {
        expect(_typeOf(_type(t)), ApiErrorType.timeout);
      }
      expect(
        _typeOf(_type(DioExceptionType.connectionError)),
        ApiErrorType.network,
      );
      for (final t in [
        DioExceptionType.cancel,
        DioExceptionType.badCertificate,
        DioExceptionType.unknown,
      ]) {
        expect(_typeOf(_type(t)), ApiErrorType.unknown);
      }
    });
  });

  group('guard', () {
    test('wraps a value', () async {
      expect(await ErrorHandler.guard(() async => 5), const Success(5));
    });

    test('maps a DioException', () async {
      expect(
        await ErrorHandler.guard<int>(() => throw _status(404)),
        const Failure<int>(ApiError(ApiErrorType.notFound, statusCode: 404)),
      );
    });

    test('invalid response data becomes unknown, never a crash', () async {
      for (final thrown in [
        const InvalidDataException('negative price'),
        const FormatException('bad json'),
      ]) {
        final result = await ErrorHandler.guard<int>(() => throw thrown);
        expect(result.errorOrNull?.type, ApiErrorType.unknown);
        expect(result.errorOrNull?.cause, thrown);
      }
      final badEnum = ArgumentError('`owner` is not a supported value');
      expect(
        (await ErrorHandler.guard<int>(() => throw badEnum)).errorOrNull,
        ApiError(ApiErrorType.unknown, cause: badEnum),
      );
      final badCast = await ErrorHandler.guard<int>(() async {
        const Object raw = 'not a map';
        return (raw as Map<String, Object?>).length;
      });
      expect(badCast.errorOrNull?.type, ApiErrorType.unknown);
      expect(
        const InvalidDataException('x').toString(),
        'InvalidDataException(x)',
      );
    });

    test('a programming error is not swallowed', () async {
      await expectLater(
        ErrorHandler.guard<int>(() => throw StateError('bug')),
        throwsStateError,
      );
    });
  });
}
