import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'invoice_refs_model.g.dart';

/// `{id, name}`: an invoice's seller, a return's customer or the user who
/// processed it.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class PersonRefModel {
  const new({required this.id, required this.name});

  factory fromJson(Map<String, Object?> json) => _$PersonRefModelFromJson(json);

  Map<String, Object?> toJson() => _$PersonRefModelToJson(this);

  final int id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is PersonRefModel && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// `{id, invoice_number}`: the invoice a return or reissue points to.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class InvoiceRefModel {
  const new({required this.id, required this.invoiceNumber});

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceRefModelFromJson(json);

  Map<String, Object?> toJson() => _$InvoiceRefModelToJson(this);

  final int id;
  final String invoiceNumber;

  @override
  bool operator ==(Object other) =>
      other is InvoiceRefModel &&
      other.id == id &&
      other.invoiceNumber == invoiceNumber;

  @override
  int get hashCode => Object.hash(id, invoiceNumber);
}
