import 'package:dental_warehouse/core/logic/network/api_result.dart';

/// Thrown by a recognizer whose data source failed (offline, server).
/// `RecognitionPipeline` reports that source as failed and keeps the
/// others' results.
final class RecognizerFailure implements Exception {
  const new(this.error);

  final ApiError error;

  @override
  String toString() => 'RecognizerFailure(${error.type})';
}
