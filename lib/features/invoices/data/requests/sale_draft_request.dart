import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:json_annotation/json_annotation.dart';

part 'sale_draft_request.g.dart';

/// Bodies of the server draft flow (docs/api_contract.md "Sale"). Amounts
/// the user typed are sent as their decimal text's number, never computed.

/// `POST /invoices/draft`. The app always sends [priceTier] `first`: left
/// out, an older server takes the tier stored on the customer.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class OpenDraftRequest {
  const new({this.customerId, this.priceTier, this.notes});

  final int? customerId;
  final PriceTier? priceTier;
  final String? notes;

  Map<String, Object?> toJson() => _$OpenDraftRequestToJson(this);
}

/// `POST /invoices/{id}/items`: by [productId] or by [barcode].
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class AddItemRequest {
  const new product(
    int this.productId, {
    required this.quantity,
    this.priceTier,
    this.productUnitId,
  }) : barcode = null;

  const new barcode(String this.barcode, {required this.quantity})
    : productId = null,
      priceTier = null,
      productUnitId = null;

  final int? productId;
  final String? barcode;
  final int quantity;

  /// The price the line starts on; left out it is the first.
  final PriceTier? priceTier;

  /// `units[].id` (not `unit_id`); left out it is the base unit.
  final int? productUnitId;

  Map<String, Object?> toJson() => _$AddItemRequestToJson(this);
}

/// `POST /invoices/{id}/scan/{scan_id}/confirm`: the product the seller
/// picked. The server moves the whole line to [priceTier].
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class ConfirmScanRequest {
  const new({
    required this.productId,
    required this.priceTier,
    this.quantity = 1,
    this.productUnitId,
  });

  final int productId;
  final int quantity;
  final PriceTier priceTier;
  final int? productUnitId;

  Map<String, Object?> toJson() => _$ConfirmScanRequestToJson(this);
}

/// `PATCH /invoices/draft/{id}/items/{item_id} {product_unit_id}`: sells one
/// line in another unit, at that unit's list price.
@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
final class LineUnitRequest {
  const new(this.productUnitId);

  final int productUnitId;

  Map<String, Object?> toJson() => _$LineUnitRequestToJson(this);
}

/// `PATCH /invoices/draft/{id}/items/{item_id}`, and the `quantity` of an item
/// return.
@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
final class QuantityRequest {
  const new(this.quantity);

  final int quantity;

  Map<String, Object?> toJson() => _$QuantityRequestToJson(this);
}

/// `PATCH /invoices/draft/{id}/items/{item_id} {price_tier}`: sells one
/// line at its other price.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class LinePriceTierRequest {
  const new(this.priceTier, {this.productUnitId});

  final PriceTier priceTier;

  /// Only after `unit_changed`.
  final int? productUnitId;

  Map<String, Object?> toJson() => _$LinePriceTierRequestToJson(this);
}

/// `PATCH /invoices/{id}`: only the keys that change are sent.
/// `price_tier` is never sent: the server would move **every** line to it.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class UpdateDraftRequest {
  const new({this.customerId, this.notes});

  final int? customerId;
  final String? notes;

  Map<String, Object?> toJson() => _$UpdateDraftRequestToJson(this);
}

/// `PUT /invoices/{id}/prices`: unit prices in [currency].
@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
final class EditPricesRequest {
  const new({required this.currency, required this.items});

  final MoneyCurrency currency;
  final List<EditedPriceRequest> items;

  Map<String, Object?> toJson() => _$EditPricesRequestToJson(this);
}

/// One line of [EditPricesRequest].
@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
final class EditedPriceRequest {
  const new({required this.id, required this.adjustedUnitPrice});

  final int id;

  @JsonKey(toJson: amountJson)
  final MoneyValue adjustedUnitPrice;

  Map<String, Object?> toJson() => _$EditedPriceRequestToJson(this);
}

/// `POST /invoices/{id}/finalize`.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class FinalizeRequest {
  const new({
    required this.paymentMode,
    required this.paymentCurrency,
    this.paymentMethod = PaymentMethod.cash,
    this.dueDate,
  });

  /// `full` or `debt`: never `partial`, and never a `paid_amount`.
  final PaymentMode paymentMode;
  final MoneyCurrency paymentCurrency;
  final PaymentMethod paymentMethod;

  @JsonKey(toJson: dateJson)
  final DateTime? dueDate;

  Map<String, Object?> toJson() => _$FinalizeRequestToJson(this);
}

/// An amount as JSON: the number of its exact decimal text.
num amountJson(MoneyValue value) => num.parse(value.toDecimalString());

num? amountJsonOrNull(MoneyValue? value) =>
    value == null ? null : amountJson(value);

/// `YYYY-MM-DD`.
String? dateJson(DateTime? date) => date == null
    ? null
    : '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

/// `POST /invoices/{id}/cancel` on a draft: [reason] is left out when the
/// seller gave none.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class CancelDraftRequest {
  const new(this.reason);

  final String? reason;

  Map<String, Object?> toJson() => _$CancelDraftRequestToJson(this);
}
