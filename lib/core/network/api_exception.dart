import 'package:dental_warehouse/core/error/failure.dart';

/// Carries a mapped [Failure] inside a `DioException.error`.
///
/// Only the data layer sees it; repositories turn it into `Err(failure)`.
final class ApiException implements Exception {
  const new(this.failure);

  final Failure failure;

  @override
  String toString() => 'ApiException($failure)';
}
