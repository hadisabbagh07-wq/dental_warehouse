import 'package:dental_warehouse/core/error/failure.dart';
import 'package:dental_warehouse/core/error/result.dart';
import 'package:dental_warehouse/core/network/api_exception.dart';
import 'package:dental_warehouse/core/network/dio_error_mapper.dart';
import 'package:dio/dio.dart';

/// Runs an API call and its DTO parsing, returning a [Result].
///
/// Use in every `Api...Repository` method so no exception escapes the data
/// layer. Invalid payloads (`FormatException`, `TypeError` from a bad cast,
/// or a [DtoValidationException]) become [UnknownFailure].
Future<Result<T>> runApiCall<T>(Future<T> Function() call) async {
  try {
    return Success(await call());
  } on DioException catch (e) {
    return Err(mapDioException(e));
  } on ApiException catch (e) {
    return Err(e.failure);
  } on DtoValidationException catch (e) {
    return Err(UnknownFailure(e));
  } on FormatException catch (e) {
    return Err(UnknownFailure(e));
    // A bad cast while parsing a malformed payload surfaces as TypeError;
    // it is bad server data, not an app bug, so it becomes a Failure.
    // ignore: avoid_catching_errors
  } on TypeError catch (e) {
    return Err(UnknownFailure(e));
  }
}

/// Thrown by DTO mappers when a response has the right shape but bad values
/// (for example a negative price). Caught by [runApiCall].
final class DtoValidationException implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => 'DtoValidationException($message)';
}
