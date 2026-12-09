import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const error = ApiError(ApiErrorType.notFound, statusCode: 404);

  test('Success exposes data and no error', () {
    const ApiResult<int> result = Success(3);
    expect(result.isSuccess, isTrue);
    expect(result.dataOrNull, 3);
    expect(result.errorOrNull, isNull);
    expect(result.map((v) => v * 2), const Success(6));
    expect(result.when(success: (d) => 'ok $d', failure: (_) => 'no'), 'ok 3');
    expect(result.toString(), 'Success(3)');
  });

  test('Failure exposes the error and no data', () {
    const ApiResult<int> result = Failure(error);
    expect(result.isSuccess, isFalse);
    expect(result.dataOrNull, isNull);
    expect(result.errorOrNull, error);
    expect(result.map((v) => v * 2), const Failure<int>(error));
    expect(
      result.when(success: (_) => 'ok', failure: (e) => e.type.name),
      'notFound',
    );
    expect(result.toString(), contains('notFound'));
  });

  test('equality is by value', () {
    expect(const Success(1), const Success(1));
    expect(const Success(1).hashCode, const Success(1).hashCode);
    expect(const Success(1), isNot(const Success(2)));
    expect(const Failure<int>(error), const Failure<int>(error));
    expect(
      const Failure<int>(error).hashCode,
      const Failure<int>(error).hashCode,
    );
  });

  group('ApiError', () {
    const a = ApiError(
      ApiErrorType.validation,
      statusCode: 422,
      message: 'm',
      fieldErrors: {
        'email': ['bad'],
      },
    );

    test('equality covers type, status, message and field errors', () {
      const same = ApiError(
        ApiErrorType.validation,
        statusCode: 422,
        message: 'm',
        fieldErrors: {
          'email': ['bad'],
        },
      );
      expect(a, same);
      expect(a.hashCode, same.hashCode);
      expect(a, isNot(const ApiError(ApiErrorType.validation)));
      expect(
        a,
        isNot(
          const ApiError(
            ApiErrorType.validation,
            statusCode: 422,
            message: 'm',
            fieldErrors: {
              'email': ['other'],
            },
          ),
        ),
      );
      expect(
        a,
        isNot(
          const ApiError(
            ApiErrorType.validation,
            statusCode: 422,
            message: 'm',
            fieldErrors: {
              'name': ['bad'],
            },
          ),
        ),
      );
      expect(
        a,
        isNot(
          const ApiError(
            ApiErrorType.validation,
            statusCode: 422,
            message: 'm',
            fieldErrors: {
              'email': ['bad', 'worse'],
            },
          ),
        ),
      );
    });

    test('equality covers the code and field codes', () {
      const coded = ApiError(
        ApiErrorType.validation,
        code: 'invalid_lines',
        fieldCodes: {'lines.0.quantity': 'insufficient_stock'},
      );
      const same = ApiError(
        ApiErrorType.validation,
        code: 'invalid_lines',
        fieldCodes: {'lines.0.quantity': 'insufficient_stock'},
      );
      expect(coded, same);
      expect(coded.hashCode, same.hashCode);
      expect(
        coded,
        isNot(
          const ApiError(
            ApiErrorType.validation,
            fieldCodes: {'lines.0.quantity': 'insufficient_stock'},
          ),
        ),
      );
      expect(
        coded,
        isNot(
          const ApiError(
            ApiErrorType.validation,
            code: 'invalid_lines',
            fieldCodes: {'lines.0.quantity': 'below_cost'},
          ),
        ),
      );
      expect(
        coded,
        isNot(const ApiError(ApiErrorType.validation, code: 'invalid_lines')),
      );
    });

    test('the cause is for logs only and never affects equality', () {
      expect(
        const ApiError(ApiErrorType.unknown, cause: 'x'),
        const ApiError(ApiErrorType.unknown, cause: 'y'),
      );
    });

    test("errorsFor returns a field's messages or none", () {
      expect(a.errorsFor('email'), ['bad']);
      expect(a.errorsFor('name'), isEmpty);
      expect(a.toString(), contains('validation'));
    });
  });
}
