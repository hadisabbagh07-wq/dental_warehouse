import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';

void main() {
  ApiError handle(ApiFixture f) {
    final options = RequestOptions(path: f.path);
    return ErrorHandler.handle(
      DioException.badResponse(
        statusCode: f.status,
        requestOptions: options,
        response: Response<Object?>(
          requestOptions: options,
          statusCode: f.status,
          data: f.response,
        ),
      ),
    );
  }

  final errors = allApiFixtures().where((f) => f.status >= 400).toList();

  // v12's "return_window_closed" example answers validation_failed (a
  // replaced invoice), so that code has no example of its own (Backend
  // follow-ups). invoice_edit_forbidden is new in v12.
  test('the collection has error examples for every error_code', () {
    final codes = {
      for (final f in errors)
        (f.response['data']! as Map<String, Object?>)['error_code'],
    };
    expect(codes, {
      'validation_failed',
      'invalid_credentials',
      'unauthenticated',
      'forbidden',
      'invoice_edit_forbidden',
      'not_found',
      'product_not_found',
      'draft_not_found',
      'insufficient_stock',
      'below_cost',
      'customer_required',
      'too_many_requests',
      'service_busy',
      'server_error',
    });
  });

  test('every error example: type from status, message, code, fields', () {
    for (final f in errors) {
      final data = f.response['data']! as Map<String, Object?>;
      final error = handle(f);
      expect(error.statusCode, f.status, reason: f.name);
      expect(error.type, ErrorHandler.typeForStatus(f.status), reason: f.name);
      expect(error.message, f.response['message'], reason: f.name);
      expect(error.code, data['error_code'], reason: f.name);
      final fields = (data['errors'] as Map<String, Object?>?) ?? const {};
      expect(
        error.fieldErrors.keys.toSet(),
        fields.keys.toSet(),
        reason: f.name,
      );
    }
  });

  test('statuses map to types', () {
    expect(ErrorHandler.typeForStatus(401), ApiErrorType.unauthorized);
    expect(ErrorHandler.typeForStatus(403), ApiErrorType.permission);
    expect(ErrorHandler.typeForStatus(404), ApiErrorType.notFound);
    expect(ErrorHandler.typeForStatus(422), ApiErrorType.validation);
    expect(ErrorHandler.typeForStatus(429), ApiErrorType.rateLimited);
    expect(ErrorHandler.typeForStatus(500), ApiErrorType.server);
    expect(ErrorHandler.typeForStatus(503), ApiErrorType.server);
    expect(ErrorHandler.typeForStatus(418), ApiErrorType.unknown);
  });

  test('wrong credentials and an expired session differ by code', () {
    final wrong = handle(
      apiFixture(
        '15_error_codes_reference/'
        'invalid_credentials_401_wrong_email_password_on_login__'
        'invalid_credentials_401',
      ),
    );
    final expired = handle(
      apiFixture(
        '15_error_codes_reference/'
        'unauthenticated_401_missing_expired_revoked_token__'
        'unauthenticated_401',
      ),
    );
    expect(wrong.type, ApiErrorType.unauthorized);
    expect(expired.type, ApiErrorType.unauthorized);
    expect(wrong.code, 'invalid_credentials');
    expect(expired.code, 'unauthenticated');
  });

  test('field errors keep Laravel keys such as items.3.quantity', () {
    final error = handle(
      apiFixture(
        '15_error_codes_reference/'
        'insufficient_stock_422_quantity_above_stock__insufficient_stock_422',
      ),
    );
    expect(error.errorsFor('items.3.quantity'), ['المتاح: 23']);
  });

  test('the top-level int code is the status, never a reason', () {
    final options = RequestOptions(path: '/x');
    final error = ErrorHandler.handle(
      DioException.badResponse(
        statusCode: 404,
        requestOptions: options,
        response: Response<Object?>(
          requestOptions: options,
          statusCode: 404,
          data: const {
            'success': false,
            'code': 404,
            'message': 'm',
            'data': null,
          },
        ),
      ),
    );
    expect(error.code, isNull);
    expect(error.message, 'm');
  });
}
