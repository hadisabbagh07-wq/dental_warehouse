import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'invoices_list_state.freezed.dart';

/// What the list shows: a search ([text]: invoice number or customer
/// name / shop) and an optional date range ([from]..[to], whole days).
@freezed
abstract class InvoicesListQuery with _$InvoicesListQuery {
  const factory({
    @Default('') String text,
    DateTime? from,
    DateTime? to,

    /// Only final invoices with something still owed ("الديون").
    @Default(false) bool debtsOnly,
  }) = _InvoicesListQuery;

  const new _();

  bool get searching => text.isNotEmpty;

  bool get hasRange => from != null || to != null;
}

/// State of the invoices list (newest first). Every state carries the
/// [query] it belongs to, so the search and range chip show what the list
/// shows.
@freezed
sealed class InvoicesListState with _$InvoicesListState {
  const factory initial({
    @Default(InvoicesListQuery()) InvoicesListQuery query,
  }) = InvoicesListInitial;

  /// First page of [query] on its way (skeleton rows).
  const factory loading({required InvoicesListQuery query}) =
      InvoicesListLoading;

  /// [loadingMore]: the next page is on its way. [staleError]: a refresh
  /// or next page failed; the rows on screen stay and a banner says why.
  const factory success({
    required List<InvoiceModel> invoices,
    required InvoicesListQuery query,
    required int page,
    required bool hasMore,
    @Default(false) bool loadingMore,
    ApiError? staleError,
  }) = InvoicesListSuccess;

  /// Nothing for [query]: no sales yet, no search results, or nothing in
  /// the range.
  const factory empty({required InvoicesListQuery query}) = InvoicesListEmpty;

  /// The typed invoice number belongs to another seller (`403`): workers
  /// see only their own invoices.
  const factory foreign({
    required InvoicesListQuery query,
    required String number,
  }) = InvoicesListForeign;

  const factory failure({
    required ApiError error,
    required InvoicesListQuery query,
  }) = InvoicesListFailure;

  const new _();

  @override
  InvoicesListQuery get query;
}
