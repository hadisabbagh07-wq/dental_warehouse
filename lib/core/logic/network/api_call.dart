import 'package:dental_warehouse/core/data/models/base_response.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';

/// The one place a [BaseResponse] becomes an [ApiResult] (ADR-0005).
///
/// Runs [call] (a Retrofit method) inside [ErrorHandler.guard], so a
/// non-2xx answer becomes a typed [ApiError] from its envelope, and bad data
/// becomes [ApiErrorType.unknown] instead of a crash. A 2xx envelope with
/// `success: false` or no `data` is bad data too.
Future<ApiResult<T>> apiCall<T extends Object>(
  Future<BaseResponse<T>> Function() call,
) => ErrorHandler.guard(() async {
  final response = await call();
  final data = response.data;
  if (!response.success || data == null) {
    throw const InvalidDataException('Envelope without data');
  }
  return data;
});

/// For endpoints whose `data` is `null` (logout, delete).
Future<ApiResult<void>> apiCallNoData(
  Future<BaseResponse<Object?>> Function() call,
) => ErrorHandler.guard(() async {
  final response = await call();
  if (!response.success) {
    throw const InvalidDataException('Envelope with success: false');
  }
});
