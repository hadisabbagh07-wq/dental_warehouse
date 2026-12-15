import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/logic/network/api_call.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BaseResponse<T> ok<T>(T? data, {bool success = true}) =>
      BaseResponse(success: success, code: 200, message: 'تم', data: data);

  test('a successful envelope gives its data', () async {
    expect(await apiCall(() async => ok(42)), const Success(42));
  });

  test('success: false or no data is invalid data, never a crash', () async {
    expect(
      (await apiCall(() async => ok(42, success: false))).errorOrNull?.type,
      ApiErrorType.unknown,
    );
    expect(
      (await apiCall<int>(() async => ok<int>(null))).errorOrNull?.type,
      ApiErrorType.unknown,
    );
  });

  test('a non-2xx answer becomes its typed error', () async {
    final options = RequestOptions(path: '/customers/9');
    final result = await apiCall<int>(
      () async => throw DioException.badResponse(
        statusCode: 404,
        requestOptions: options,
        response: Response<Object?>(
          requestOptions: options,
          statusCode: 404,
          data: const {
            'success': false,
            'code': 404,
            'message': 'الزبون غير موجود.',
            'data': {'error_code': 'not_found'},
          },
        ),
      ),
    );
    final error = result.errorOrNull!;
    expect(error.type, ApiErrorType.notFound);
    expect(error.code, 'not_found');
    expect(error.message, 'الزبون غير موجود.');
  });

  test('apiCallNoData accepts a null payload', () async {
    expect(
      await apiCallNoData(() async => ok<Object?>(null)),
      isA<Success<void>>(),
    );
    expect(
      (await apiCallNoData(() async => ok<Object?>(null, success: false)))
          .errorOrNull
          ?.type,
      ApiErrorType.unknown,
    );
  });
}
