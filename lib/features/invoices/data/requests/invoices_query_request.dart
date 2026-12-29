import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:json_annotation/json_annotation.dart';

part 'invoices_query_request.g.dart';

/// Query of `GET /invoices` (newest first). Workers get only their own
/// invoices whatever is sent.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class InvoicesQueryRequest {
  const new({
    this.status,
    this.paymentStatus,
    this.sellerId,
    this.customerName,
    this.search,
    this.dateFrom,
    this.dateTo,
    this.page = 1,
    this.perPage = defaultPerPage,
  });

  static const defaultPerPage = 15;

  final InvoiceStatus? status;

  /// Comma-separated `payment_status` values; [debts] for unpaid invoices.
  final String? paymentStatus;

  /// With [status] `final`: something is still owed.
  static const debts = 'unpaid,partial';

  /// One seller's invoices, for an admin; ignored for a worker.
  final int? sellerId;

  /// Matches the customer's name and shop name.
  final String? customerName;

  /// Also matches the invoice number.
  final String? search;

  @JsonKey(toJson: dateJson)
  final DateTime? dateFrom;

  @JsonKey(toJson: dateJson)
  final DateTime? dateTo;
  final int page;
  final int perPage;

  Map<String, Object?> toJson() => _$InvoicesQueryRequestToJson(this);
}
