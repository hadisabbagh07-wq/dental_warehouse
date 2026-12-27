import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_state.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'catalog_cart_state.freezed.dart';

/// Something to tell the seller once (a snackbar).
@freezed
sealed class CatalogCartNotice with _$CatalogCartNotice {
  /// The product joined the invoice.
  const factory added(String productName) = CatalogCartAdded;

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
    /// product id. Zero: the product leaves the invoice.
    @Default(<int, int>{}) Map<int, int> wanted,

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
  int quantityOf(int productId) =>
      wanted[productId] ?? lineOf(productId)?.quantity ?? 0;

  InvoiceItemModel? lineOf(int productId) =>
      invoice?.items.where((i) => i.productId == productId).firstOrNull;

  /// Different products on the invoice.
  int get productCount => {...?invoice?.items.map((i) => i.productId)}.length;
}
