import 'package:dental_warehouse/core/error/failure.dart';

/// Carries a [Failure] through APIs that report errors by throwing, such
/// as `AsyncValue` in Riverpod notifiers. Domain and data code still
/// return `Result` (ADR-0001); only presentation state uses this.
final class FailureException implements Exception {
  const new(this.failure);

  final Failure failure;

  @override
  String toString() => 'FailureException($failure)';
}
