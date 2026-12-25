import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/providers/open_drafts/open_drafts_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/open_drafts/open_drafts_state.dart';

/// The drafts [sellerId] left open (`GET /invoices?status=draft`). The
/// server leaves the expired ones out. An admin sees only their own too
/// (ADR-0008, D3).
class OpenDraftsCubit extends Cubit<OpenDraftsState> {
  new(this._reader, this._sale, {required this.sellerId})
    : super(const OpenDraftsState.loading());

  final InvoiceReader _reader;
  final SaleDraftCubit _sale;
  final int sellerId;

  /// The most the server sends at once. Drafts live for 120 minutes, so one
  /// seller never has more.
  static const perPage = 100;

  /// Only the newest request may change the state.
  int _request = 0;

  /// First load and "retry": shows the skeleton.
  Future<void> load() async {
    emit(const OpenDraftsState.loading());
    await _fetch();
  }

  /// Pull to refresh, and back from a sale: keeps the rows on screen.
  Future<void> refresh() => state is OpenDraftsSuccess ? _fetch() : load();

  Future<void> _fetch() async {
    final request = ++_request;
    final result = await _reader.invoices(
      InvoicesQueryRequest(
        status: InvoiceStatus.draft,
        sellerId: sellerId,
        perPage: perPage,
      ),
    );
    if (isClosed || request != _request) return;
    final current = state;
    emit(switch ((result, current)) {
      (Success(:final data), _) when data.items.isEmpty =>
        const OpenDraftsState.empty(),
      (Success(:final data), OpenDraftsSuccess(:final openingId)) =>
        OpenDraftsState.success(drafts: data.items, openingId: openingId),
      (Success(:final data), _) => OpenDraftsState.success(drafts: data.items),
      (Failure(:final error), final OpenDraftsSuccess s) => s.copyWith(
        staleError: error,
      ),
      (Failure(:final error), _) => OpenDraftsState.failure(error: error),
    });
  }

  /// Makes [draftId] the current sale. Answers why it could not, or null.
  /// A draft that is gone leaves the list.
  Future<ApiError?> open(int draftId) async {
    final before = state;
    if (before is! OpenDraftsSuccess || before.openingId != null) return null;
    emit(before.copyWith(openingId: draftId));
    final error = await _sale.switchTo(draftId);
    if (isClosed) return error;
    if (state case final OpenDraftsSuccess s) emit(s.copyWith(openingId: null));
    if (error?.type == ApiErrorType.notFound) await refresh();
    return error;
  }
}
