import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_state.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_cart_state.freezed.dart';

/// One product in one unit: each has its own line. `unit` is null for the
/// base unit and for a product without units.
typedef CartKey = ({int product, int? unit});

CartKey cartKeyOf(int productId, ProductUnitModel? unit) =>
    (product: productId, unit: unit == null || unit.isBase ? null : unit.id);

/// Something to tell the seller once (a snackbar).
@freezed
sealed class CatalogCartNotice with _$CatalogCartNotice {
  /// The product joined the invoice.
  const factory added(String productName, {String? unit}) = CatalogCartAdded;

  /// The server said no; [action] picks the message.
  const factory refused(ApiError error, SaleAction action) = CatalogCartRefused;
}

/// The open invoice as the catalog shows it.
@freezed
abstract class CatalogCartState with _$CatalogCartState {
  const factory({
    /// The open draft as the server sent it last; null when none is open.
    InvoiceModel? invoice,

    /// Quantities the seller chose that the server has not answered yet, by
    /// product and unit. Zero: the line leaves the invoice.
    @Default(<CartKey, int>{}) Map<CartKey, int> wanted,

    /// The device has a network.
    @Default(true) bool connected,

    /// The last draft call failed for lack of a connection.
    @Default(false) bool draftOffline,

    /// Products with nothing left in stock, found out by a refusal.
    @Default(<int>{}) Set<int> soldOut,
    CatalogCartNotice? notice,
  }) = _CatalogCartState;

  const new _();

  /// Changing the draft needs the server.
  bool get canEdit => connected && !draftOffline;

  /// The quantity to show on a product's card; 0: not on the invoice.
  int quantityOf(int productId, [ProductUnitModel? unit]) =>
      wanted[cartKeyOf(productId, unit)] ??
      lineOf(productId, unit)?.quantity ??
      0;

  InvoiceItemModel? lineOf(int productId, [ProductUnitModel? unit]) =>
      invoice?.items.where((i) => i.sells(productId, unit)).firstOrNull;

  /// The unit a card shows until the seller picks one there; null: the
  /// [product] is not on the invoice.
  ProductUnitModel? unitOnInvoice(ProductModel product) =>
      product.units.where((u) => quantityOf(product.id, u) > 0).firstOrNull;

  /// Different products on the invoice.
  int get productCount => {...?invoice?.items.map((i) => i.productId)}.length;
}
