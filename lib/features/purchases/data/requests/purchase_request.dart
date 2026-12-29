import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/validation/purchase_draft.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:json_annotation/json_annotation.dart';

part 'purchase_request.g.dart';

/// Body of `POST /purchases` (docs/api_contract.md "Purchases"). Admin only.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class PurchaseRequest {
  const new({
    required this.supplierName,
    required this.currency,
    required this.items,
    this.supplierInvoiceNumber,
    this.purchasedAt,
    this.updateCostPrice = true,
    this.notes,
  });

  /// The body for a validated [draft].
  factory fromDraft(PurchaseDraft draft) => PurchaseRequest(
    supplierName: draft.supplierName,
    supplierInvoiceNumber: draft.supplierInvoiceNumber,
    purchasedAt: draft.purchasedAt,
    currency: MoneyCurrency.of(draft.currency),
    updateCostPrice: draft.updateCostPrice,
    notes: draft.notes,
    items: [
      for (final l in draft.lines)
        PurchaseLineRequest(
          productId: l.productId,
          productUnitId: l.productUnitId,
          barcode: l.barcode,
          quantity: l.quantity,
          unitCost: l.unitCost,
          firstPrice: l.firstPrice,
          secondPrice: l.secondPrice,
        ),
    ],
  );

  final String supplierName;
  final String? supplierInvoiceNumber;

  /// Default today on the server.
  @JsonKey(toJson: dateJson)
  final DateTime? purchasedAt;

  /// The currency of every `unit_cost` and new price on the lines.
  final MoneyCurrency currency;

  /// On by default in the app (Saleh, 2026-12-17).
  final bool updateCostPrice;
  final String? notes;
  final List<PurchaseLineRequest> items;

  Map<String, Object?> toJson() => _$PurchaseRequestToJson(this);
}

/// One line: [productId] or [barcode], [quantity], [unitCost], and
/// optional new selling prices, all in the purchase's currency.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class PurchaseLineRequest {
  const new({
    required this.quantity,
    required this.unitCost,
    this.productId,
    this.productUnitId,
    this.barcode,
    this.firstPrice,
    this.secondPrice,
  }) : assert(
         (productId == null) != (barcode == null),
         'a line has a product_id or a barcode',
       );

  final int? productId;

  /// The unit of [quantity], [unitCost] and the new prices (`units[].id`).
  final int? productUnitId;
  final String? barcode;
  final int quantity;

  @JsonKey(toJson: amountJson)
  final MoneyValue unitCost;

  @JsonKey(toJson: amountJsonOrNull)
  final MoneyValue? firstPrice;

  @JsonKey(toJson: amountJsonOrNull)
  final MoneyValue? secondPrice;

  Map<String, Object?> toJson() => _$PurchaseLineRequestToJson(this);
}
