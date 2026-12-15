import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'base_response.g.dart';

/// The envelope of every response, success or error
/// (docs/api_contract.md): `{success, code, message, data}`. [code] is the
/// real HTTP status; [message] is Arabic text for the user.
@immutable
@JsonSerializable(
  fieldRename: FieldRename.snake,
  genericArgumentFactories: true,
  createToJson: false,
)
final class BaseResponse<T> {
  const new({
    required this.success,
    required this.code,
    required this.message,
    this.data,
  });

  factory fromJson(
    Map<String, Object?> json,
    T Function(Object? json) fromJsonT,
  ) => _$BaseResponseFromJson(json, fromJsonT);

  final bool success;
  final int code;
  final String message;

  /// The payload: an object, a list, a page, or null (logout, delete).
  final T? data;
}
