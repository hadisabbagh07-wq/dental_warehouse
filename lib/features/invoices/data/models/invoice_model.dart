import 'package:dental_warehouse/core/constants/design/k_price_labels.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_refs_model.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

export 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart'
    show PriceLabelSet, PriceNames, PriceTier;

export 'invoice_enums.dart';
export 'invoice_refs_model.dart';

part 'invoice_model.g.dart';

/// A Laravel invoice (docs/api_contract.md "Invoice"): a draft being sold,
/// a final invoice, or a cancelled / replaced one. Every amount is the
/// server's; the app renders it as sent. List rows (`GET /invoices`) come
/// without [items] and [payments] (empty lists here).
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class InvoiceModel {
  const new({
    required this.id,
    required this.invoiceNumber,
    required this.status,
    required this.exchangeRate,
    required this.totals,
    required this.payment,
    required this.returns,
    required this.reissue,
    this.statusLabel,
    this.customer,
    this.seller,
    this.notes,
    this.items = const [],
    this.payments = const [],
    this.paymentStatus,
    this.expiresAt,
    this.finalizedAt,
    this.createdAt,
  });

  factory fromJson(Map<String, Object?> json) => _$InvoiceModelFromJson(json);

  Map<String, Object?> toJson() => _$InvoiceModelToJson(this);

  final int id;
  final String invoiceNumber;

  @JsonKey(unknownEnumValue: InvoiceStatus.unknown)
  final InvoiceStatus status;
  final String? statusLabel;

  /// SYP per USD the server used for this invoice.
  @SypValueConverter()
  final MoneyValue exchangeRate;

  /// `null` for a walk-in sale.
  final CustomerModel? customer;
  final PersonRefModel? seller;
  final InvoiceTotalsModel totals;
  final InvoicePaymentInfoModel payment;
  final InvoiceReturnsInfoModel returns;
  final InvoiceReissueModel reissue;
  final String? notes;
  final List<InvoiceItemModel> items;
  final List<InvoicePaymentEntryModel> payments;

  /// The same value as [InvoicePaymentInfoModel.status], at the top level.
  @JsonKey(unknownEnumValue: PaymentStatus.unknown)
  final PaymentStatus? paymentStatus;

  /// When an unfinished draft is dropped and its stock goes back; null
  /// once the invoice is final.
  final DateTime? expiresAt;
  final DateTime? finalizedAt;
  final DateTime? createdAt;

  bool get isDraft => status == InvoiceStatus.draft;

  /// Whether it was ever saved. A draft is not an invoice, nor is one that
  /// was cancelled before it was final; a cancelled final invoice is.
  bool get isInvoice => switch (status) {
    InvoiceStatus.draft => false,
    InvoiceStatus.cancelled => finalizedAt != null,
    _ => true,
  };

  /// Whether it has a receipt: not a draft, and not a cancelled invoice.
  bool get hasReceipt =>
      status == InvoiceStatus.finalized || status == InvoiceStatus.replaced;

  /// The currency a reprint shows, as on the first receipt: USD while a
  /// debt is left (debts are kept in USD), else the one it was paid in.
  Currency get receiptCurrency {
    final paid = payments.where((p) => !p.isVoided).lastOrNull;
    final owes = status == InvoiceStatus.finalized && !payment.due.usd.isZero;
    return owes || paid == null ? Currency.usd : paid.currency.currency;
  }

  InvoiceModel withItems(List<InvoiceItemModel> items) => InvoiceModel(
    id: id,
    invoiceNumber: invoiceNumber,
    status: status,
    statusLabel: statusLabel,
    exchangeRate: exchangeRate,
    customer: customer,
    seller: seller,
    totals: totals,
    payment: payment,
    returns: returns,
    reissue: reissue,
    notes: notes,
    items: items,
    payments: payments,
    paymentStatus: paymentStatus,
    expiresAt: expiresAt,
    finalizedAt: finalizedAt,
    createdAt: createdAt,
  );
}

/// `totals`: list prices ([real]) and after price edits ([adjusted]). The
/// customer owes [adjusted].
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class InvoiceTotalsModel {
  const new({required this.adjusted, this.real});

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceTotalsModelFromJson(json);

  Map<String, Object?> toJson() => _$InvoiceTotalsModelToJson(this);

  /// Super admins only (list prices). Parsed, never shown (ADR-0006).
  final MoneyPair? real;
  final MoneyPair adjusted;
}

/// `payment`.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class InvoicePaymentInfoModel {
  const new({
    required this.status,
    required this.paid,
    required this.due,
    this.summary,
    this.dueDate,
    this.isOverdue = false,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$InvoicePaymentInfoModelFromJson(json);

  Map<String, Object?> toJson() => _$InvoicePaymentInfoModelToJson(this);

  @JsonKey(unknownEnumValue: PaymentStatus.unknown)
  final PaymentStatus status;
  final MoneyPair paid;
  final MoneyPair due;

  /// The server's sentence, shown for an unknown [status].
  final String? summary;
  final DateTime? dueDate;
  final bool isOverdue;
}

/// `returns`: the return window and what was returned so far.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class InvoiceReturnsInfoModel {
  const new({
    required this.returned,
    this.windowDays,
    this.deadline,
    this.isWindowOpen = false,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceReturnsInfoModelFromJson(json);

  Map<String, Object?> toJson() => _$InvoiceReturnsInfoModelToJson(this);

  final int? windowDays;

  /// `null` on a draft.
  final DateTime? deadline;
  final bool isWindowOpen;
  final MoneyPair returned;
}

/// `reissue`: the invoice this one replaces, or the one that replaced it.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class InvoiceReissueModel {
  const new({this.reason, this.reasonLabel, this.replaces, this.replacedBy});

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceReissueModelFromJson(json);

  Map<String, Object?> toJson() => _$InvoiceReissueModelToJson(this);

  @JsonKey(unknownEnumValue: ReissueReason.unknown)
  final ReissueReason? reason;
  final String? reasonLabel;
  final InvoiceRefModel? replaces;
  final InvoiceRefModel? replacedBy;
}

/// One line. Admins and workers get only the `adjusted_*` amounts;
/// `real_*` (list prices) go to super admins and are never shown.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class InvoiceItemModel {
  const new({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.adjustedUnitPrice,
    required this.adjustedLineTotal,
    this.priceTier,
    this.categoryKey,
    this.firstPriceLabel,
    this.secondPriceLabel,
    this.productUnitId,
    this.unitName,
    this.unitFactor = 1,
    this.baseQuantity,
    this.productPriceNames,
    this.missingPrices = const {},
    this.singleUnit = false,
    this.realUnitPrice,
    this.realLineTotal,
    this.returnedQuantity = 0,
    this.returnableQuantity = 0,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$InvoiceItemModelFromJson(json);

  Map<String, Object?> toJson() => _$InvoiceItemModelToJson(this);

  final int id;
  final int productId;
  final String productName;
  final int quantity;

  /// Which of the product's two prices this line is sold at. A new line
  /// starts on `first`; the seller switches it with
  /// `PATCH /invoices/draft/{id}/items/{item} {price_tier}`. Null when
  /// the server sends a value the app does not know: the line then shows
  /// neither a price name nor a switch.
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final PriceTier? priceTier;

  /// The product's main category key, which names the two prices
  /// (`KPriceLabels`). Null when that category has no key; the repo then
  /// names the line from the cached catalog.
  final String? categoryKey;

  /// What the server calls this line's two prices (v15).
  final String? firstPriceLabel;
  final String? secondPriceLabel;

  /// The unit sold (`units[].id`), its name and how many base units one of
  /// it holds. A product without units has no id and no name, factor 1.
  /// [quantity] and the prices are of this unit.
  final int? productUnitId;
  final String? unitName;
  final int unitFactor;

  /// [quantity] in the product's base unit, as the server counts it.
  final int? baseQuantity;

  /// The price names of the product, when the device knows it: the repo
  /// fills them from the cached catalog, for an older server that sends only
  /// [categoryKey].
  @JsonKey(includeFromJson: false, includeToJson: false)
  final PriceNames? productPriceNames;

  /// The prices the product does not have yet, when the device knows it:
  /// the line cannot be switched to them.
  @JsonKey(includeFromJson: false, includeToJson: false)
  final Set<PriceTier> missingPrices;

  /// The device knows the product has no other unit to switch to.
  @JsonKey(includeFromJson: false, includeToJson: false)
  final bool singleUnit;
  final int returnedQuantity;
  final int returnableQuantity;
  final MoneyPair? realUnitPrice;
  final MoneyPair adjustedUnitPrice;
  final MoneyPair? realLineTotal;
  final MoneyPair adjustedLineTotal;

  /// The names of this line's two prices: the server's, the cached
  /// product's, else by [categoryKey].
  PriceNames get priceLabels {
    final names = priceLabelsFor(
      key: categoryKey,
      parentKey: null,
      table: KPriceLabels.byMainKey,
      own: (first: firstPriceLabel, second: secondPriceLabel),
    );
    return names is ServerPriceNames ? names : productPriceNames ?? names;
  }

  /// Whether this line sells [unit] (null: the base unit) of
  /// [productId]. The server keeps one line per unit.
  bool sells(int productId, ProductUnitModel? unit) =>
      this.productId == productId &&
      (unit == null || unit.isBase
          ? unitFactor == 1
          : productUnitId == unit.id);

  /// This line with what the device knows of its [product]: the names of
  /// its prices and the missing ones. A [categoryKey] the server sent stays.
  InvoiceItemModel describedBy(ProductModel product) => InvoiceItemModel(
    id: id,
    productId: productId,
    productName: productName,
    quantity: quantity,
    priceTier: priceTier,
    categoryKey: categoryKey ?? product.category.mainKey,
    firstPriceLabel: firstPriceLabel,
    secondPriceLabel: secondPriceLabel,
    productUnitId: productUnitId,
    unitName: unitName,
    unitFactor: unitFactor,
    baseQuantity: baseQuantity,
    productPriceNames: switch (product.priceLabels) {
      final ServerPriceNames names => names,
      _ => null,
    },
    missingPrices:
        product.unit(productUnitId)?.missingPrices ?? product.missingPrices,
    singleUnit: product.units.length == 1,
    returnedQuantity: returnedQuantity,
    returnableQuantity: returnableQuantity,
    realUnitPrice: realUnitPrice,
    adjustedUnitPrice: adjustedUnitPrice,
    realLineTotal: realLineTotal,
    adjustedLineTotal: adjustedLineTotal,
  );

  /// Only when the server sent the list price (super admin): admins and
  /// workers never see it, so for them a line is never shown as edited.
  bool get isPriceEdited =>
      realUnitPrice != null && adjustedUnitPrice != realUnitPrice;
}

/// One entry of `payments` on an invoice.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class InvoicePaymentEntryModel {
  const new({
    required this.paymentId,
    required this.amount,
    required this.currency,
    this.method = PaymentMethod.cash,
    this.paidAt,
    this.isVoided = false,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$InvoicePaymentEntryModelFromJson(json);

  Map<String, Object?> toJson() => _$InvoicePaymentEntryModelToJson(this);

  final int paymentId;
  final MoneyPair amount;

  /// The currency the customer paid in.
  final MoneyCurrency currency;

  @JsonKey(unknownEnumValue: PaymentMethod.unknown)
  final PaymentMethod method;
  final DateTime? paidAt;
  final bool isVoided;
}
