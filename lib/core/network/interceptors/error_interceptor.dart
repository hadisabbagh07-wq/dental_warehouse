import 'package:dental_warehouse/core/network/api_exception.dart';
import 'package:dental_warehouse/core/network/dio_error_mapper.dart';
import 'package:dio/dio.dart';

/// Attaches the mapped `Failure` to every failed call as an [ApiException].
final class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    handler.next(err.copyWith(error: ApiException(mapDioException(err))));
  }
}
