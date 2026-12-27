import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'sale_scan_model.g.dart';

/// What the server did with a scanned code.
@JsonEnum(fieldRename: FieldRename.snake)
enum SaleScanResult {
  /// The product is on the draft.
  autoAdded,

  /// Nothing was added: the seller picks one of the candidates.
  needsConfirmation,
}

/// `POST /invoices/{id}/scan` answer (docs/api_contract.md "Sale"). What was
/// added is read from [invoice], the draft after the scan.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
final class SaleScanModel {
  const new({
    required this.result,
    required this.invoice,
    this.scanId,
    this.candidates = const [],
  });

  factory fromJson(Map<String, Object?> json) => _$SaleScanModelFromJson(json);

  /// A result this app does not know adds nothing on its own.
  @JsonKey(unknownEnumValue: SaleScanResult.needsConfirmation)
  final SaleScanResult result;

  /// Confirms the scan (`/scan/{scan_id}/confirm`); null when it needs none.
  final int? scanId;
  final List<SaleScanCandidateModel> candidates;
  final InvoiceModel invoice;

  SaleScanModel withInvoice(InvoiceModel invoice) => SaleScanModel(
    result: result,
    scanId: scanId,
    candidates: candidates,
    invoice: invoice,
  );
}

/// One product the code may be. Only its id is read: the name, prices and
/// stock come from the catalog.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
final class SaleScanCandidateModel {
  const new(this.productId);

  factory fromJson(Map<String, Object?> json) =>
      _$SaleScanCandidateModelFromJson(json);

  @JsonKey(readValue: _readId)
  final int productId;

  /// The collection has no example: a ranked match (`product_id`) or a
  /// whole product (`id`).
  static Object? _readId(Map<dynamic, dynamic> json, String key) =>
      json[key] ?? json['id'];
}
