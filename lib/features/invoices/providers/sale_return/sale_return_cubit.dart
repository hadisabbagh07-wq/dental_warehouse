import 'dart:math';

import 'package:dental_warehouse/core/logic/business/invoice/idempotency_key.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_state.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_state.dart';

/// Picks quantities to return from a saved sale, each capped at what is
/// still returnable, shows the breakdown from `ReturnCalculator` (debt
/// first, then cash) and saves once with one idempotency key per screen.
class SaleReturnCubit extends Cubit<SaleReturnState> {
  new(this._reader, this._creator, this.id, {Random? random})
    : _random = random ?? Random.secure(),
      super(const SaleReturnState.loading());

  final InvoiceReader _reader;
  final ReturnCreator _creator;
  final SaleInvoiceId id;
  final Random _random;
  String? _key;

  /// Reads the invoice (also "retry").
  Future<void> load() async {
    emit(const SaleReturnState.loading());
    final result = await _reader.details(id);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => SaleReturnState.ready(
        details: data,
        idempotencyKey: _key ??= newIdempotencyKey(_random),
      ),
      Failure(:final error) => SaleReturnState.loadFailure(error: error),
    });
  }

  /// [quantity] of line [lineId], clamped to 0..returnable.
  void setQuantity(int lineId, int quantity) {
    final s = state;
    if (s is! SaleReturnReady || s.saving) return;
    final line = _returnable(s.details).lines
        .where((l) => l.lineId == lineId)
        .firstOrNull;
    if (line == null) return;
    final q = quantity.clamp(0, line.returnable);
    final quantities = {...s.quantities}..remove(lineId);
    if (q > 0) quantities[lineId] = q;
    emit(_settle(s.copyWith(quantities: quantities, error: null)));
  }

  /// Saves the return. Ignored while saving or with nothing picked.
  Future<void> confirm() async {
    final s = state;
    if (s is! SaleReturnReady || s.saving || s.settled == null) return;
    emit(s.copyWith(saving: true, error: null));
    final result = await _creator.createReturn(id, [
      for (final MapEntry(key: lineId, value: quantity) in s.quantities.entries)
        (lineId: lineId, quantity: quantity),
    ], idempotencyKey: s.idempotencyKey);
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        final after = await _reader.details(id);
        if (isClosed) return;
        emit(
          SaleReturnState.done(
            saved: data,
            details: after.dataOrNull ?? s.details,
          ),
        );
      case Failure(:final error)
          when error.code == ReturnErrorCodes.invalidReturn:
        // Someone returned from this invoice meanwhile: reload, cap the
        // picks to what is left, and let the user confirm again.
        final again = await _reader.details(id);
        if (isClosed) return;
        final details = again.dataOrNull ?? s.details;
        final left = {for (final l in _returnable(details).lines) l.lineId: l};
        final capped = <int, int>{
          for (final MapEntry(key: lineId, value: q) in s.quantities.entries)
            if ((left[lineId]?.returnable ?? 0) > 0)
              lineId: min(q, left[lineId]!.returnable),
        };
        emit(
          _settle(
            s.copyWith(
              details: details,
              quantities: capped,
              saving: false,
              error: error,
            ),
          ),
        );
      case Failure(:final error):
        emit(s.copyWith(saving: false, error: error));
    }
  }

  static ReturnableInvoice _returnable(InvoiceDetailsModel d) =>
      d.toReturnable();

  static SaleReturnReady _settle(SaleReturnReady s) => s.copyWith(
    settled: switch (ReturnCalculator.settle(_returnable(s.details), [
      for (final MapEntry(key: lineId, value: quantity) in s.quantities.entries)
        (lineId: lineId, quantity: quantity),
    ])) {
      final ReturnSettled settled => settled,
      ReturnRejected() => null,
    },
  );
}
