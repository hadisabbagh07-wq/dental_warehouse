import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_refs_model.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'purchase_model.g.dart';

/// `status` of a purchase invoice. Cancelling is super admin only.
@JsonEnum()
enum PurchaseStatus {
  @JsonValue('final')
  finalized,
  cancelled,
  unknown,
}

/// A purchase invoice (stock in), `POST/GET /purchases` (docs/api_contract.md
/// "Purchase"). Admin only.
///
/// [total] and the lines' `unit_cost` / `line_total` are cost amounts: the
/// API sends them to admins (backend follow-up 2), so they are parsed as
/// optional, but the app **never shows them** (CLAUDE.md section 1).
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class PurchaseModel {
  const new({
    required this.id,
    required this.purchaseNumber,
    required this.status,
    required this.supplierName,
    required this.currency,
    required this.exchangeRate,
    this.statusLabel,
    this.supplierInvoiceNumber,
    this.purchasedAt,
    this.itemsCount = 0,
    this.totalQuantity = 0,
    this.total,
    this.notes,
    this.user,
    this.cancelledBy,
    this.cancelledAt,
    this.items = const [],
    this.createdAt,
  });

  factory fromJson(Map<String, Object?> json) => _$PurchaseModelFromJson(json);

  Map<String, Object?> toJson() => _$PurchaseModelToJson(this);

  final int id;
  final String purchaseNumber;

  @JsonKey(unknownEnumValue: PurchaseStatus.unknown)
  final PurchaseStatus status;
  final String? statusLabel;
  final String supplierName;
  final String? supplierInvoiceNumber;

  /// `YYYY-MM-DD`.
  final DateTime? purchasedAt;
  final MoneyCurrency currency;

  @SypValueConverter()
  final MoneyValue exchangeRate;
  final int itemsCount;
  final int totalQuantity;

  /// Cost: never shown.
  final MoneyPair? total;
  final String? notes;
  final PersonRefModel? user;
  final PersonRefModel? cancelledBy;
  final DateTime? cancelledAt;

  /// Empty in list items.
  final List<PurchaseItemModel> items;
  final DateTime? createdAt;
}

/// One line of a purchase invoice.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class PurchaseItemModel {
  const new({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    this.productCode,
    this.barcode,
    this.stockQuantityNow,
    this.unitCost,
    this.lineTotal,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$PurchaseItemModelFromJson(json);

  Map<String, Object?> toJson() => _$PurchaseItemModelToJson(this);

  final int id;
  final int productId;
  final String productName;
  final String? productCode;
  final String? barcode;
  final int quantity;

  /// The product's stock after this purchase.
  final int? stockQuantityNow;

  /// Cost: never shown.
  final MoneyPair? unitCost;

  /// Cost: never shown.
  final MoneyPair? lineTotal;
}
