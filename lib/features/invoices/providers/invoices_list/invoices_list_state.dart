import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'invoices_list_state.freezed.dart';

/// State of the invoices list. Every state carries the [query] it belongs
/// to, so the day chip, filters and search show what the list shows.
@freezed
sealed class InvoicesListState with _$InvoicesListState {
  const factory initial({required InvoiceListQueryModel query}) =
      InvoicesListInitial;

  /// First page of [query] on its way (skeleton rows).
  const factory loading({required InvoiceListQueryModel query}) =
      InvoicesListLoading;

  /// [loadingMore]: the next page is on its way. [staleError]: a refresh
  /// or next page failed; the rows on screen stay and a banner says why.
  const factory success({
    required List<InvoiceSummaryModel> invoices,
    required InvoiceListQueryModel query,
    required int page,
    required bool hasMore,
    @Default(false) bool loadingMore,
    ApiError? staleError,
  }) = InvoicesListSuccess;

  /// Nothing for [query]: no sales that day, no search results, or the
  /// filters hide everything.
  const factory empty({required InvoiceListQueryModel query}) =
      InvoicesListEmpty;

  const factory failure({
    required ApiError error,
    required InvoiceListQueryModel query,
  }) = InvoicesListFailure;

  const new _();

  @override
  InvoiceListQueryModel get query;

  /// Any type or status chip is on.
  bool get filtered => query.types.isNotEmpty || query.statuses.isNotEmpty;
}
