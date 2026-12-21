import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/purchase_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/purchases/data/requests/purchase_request.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_form/purchase_form_state.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/purchases/providers/purchase_form/purchase_form_state.dart';

/// "فاتورة شراء جديدة" (admin). Validates locally first
/// (`PurchaseDraft`), then sends `POST /purchases` once: a failure is
/// never retried automatically (a retry could enter the goods twice). Unit
/// costs are typed once and never shown again.
class PurchaseFormCubit extends Cubit<PurchaseFormState> {
  new(this._repo, {Currency startCurrency = Currency.usd})
    : super(
        PurchaseFormState.editing(
          values: PurchaseFormValues(currency: startCurrency),
          initial: PurchaseFormValues(currency: startCurrency),
        ),
      );

  final PurchasesRepo _repo;
  int _nextKey = 1;

  PurchaseFormEditing? get _idle => switch (state) {
    final PurchaseFormEditing s when !s.submitting => s,
    _ => null,
  };

  /// A field changed: store the value and clear that field's errors.
  void edit(String field, PurchaseFormValues Function(PurchaseFormValues) f) {
    final s = _idle;
    if (s == null) return;
    emit(
      s.copyWith(
        values: f(s.values),
        fieldErrors: {...s.fieldErrors}..remove(field),
        error: null,
      ),
    );
  }

  /// The amounts' currency: typed amounts stay as text and are checked
  /// again on save.
  void setCurrency(Currency currency) =>
      edit(PurchaseDraft.currencyField, (v) => v.copyWith(currency: currency));

  /// Adds a found product as a new line (quantity 1), named by its
  /// category's prices when the device knows the product.
  void addProduct(ProductHit hit) => _add(
    (key) => PurchaseFormLine(
      key: key,
      productId: hit.id,
      name: hit.name,
      productCode: hit.productCode,
      labels: switch (hit) {
        KnownProductHit(:final product) => product.priceLabels,
        SearchOnlyHit() => PriceLabelSet.fallback,
      },
    ),
  );

  /// Adds a line by [barcode] for the server to look up.
  void addBarcode(String barcode) {
    final code = barcode.trim();
    if (code.isEmpty) return;
    _add(
      (key) => PurchaseFormLine(
        key: key,
        barcode: code,
        labels: PriceLabelSet.fallback,
      ),
    );
  }

  void _add(PurchaseFormLine Function(int key) make) =>
      edit(PurchaseDraft.itemsField, (v) {
        final line = make(_nextKey++);
        return v.copyWith(lines: [...v.lines, line]);
      });

  /// A line's [field] changed (`unit_cost`…): store it and clear that
  /// field's error.
  void editLine(
    int key,
    String field,
    PurchaseFormLine Function(PurchaseFormLine) f,
  ) {
    final s = _idle;
    if (s == null) return;
    final index = s.values.lines.indexWhere((l) => l.key == key);
    if (index < 0) return;
    edit(
      PurchaseDraft.lineField(index, field),
      (v) => v.copyWith(
        lines: [
          for (final l in v.lines)
            if (l.key == key) f(l) else l,
        ],
      ),
    );
  }

  /// Removes a line. Line errors are keyed by position, so they all go.
  void removeLine(int key) {
    final s = _idle;
    if (s == null) return;
    emit(
      s.copyWith(
        values: s.values.copyWith(
          lines: [
            for (final l in s.values.lines)
              if (l.key != key) l,
          ],
        ),
        fieldErrors: {
          for (final e in s.fieldErrors.entries)
            if (!e.key.startsWith('${PurchaseDraft.itemsField}.'))
              e.key: e.value,
        },
        error: null,
      ),
    );
  }

  Future<void> submit() async {
    final s = _idle;
    if (s == null) return;
    final v = s.values;
    final draft = PurchaseDraft.validate(
      supplierName: v.supplierName,
      supplierInvoiceNumber: v.supplierInvoiceNumber,
      purchasedAt: v.purchasedAt,
      currency: v.currency,
      updateCostPrice: v.updateCostPrice,
      notes: v.notes,
      lines: [
        for (final l in v.lines)
          PurchaseLineInput(
            productId: l.productId,
            barcode: l.barcode,
            quantity: l.quantity,
            unitCost: l.unitCost,
            firstPrice: l.firstPrice,
            secondPrice: l.secondPrice,
          ),
      ],
    );
    if (draft case Invalid(:final fieldErrors)) {
      emit(s.copyWith(fieldErrors: fieldErrors, error: null));
      return;
    }
    emit(s.copyWith(submitting: true, fieldErrors: const {}, error: null));
    final result = await _repo.create(
      PurchaseRequest.fromDraft(draft.valueOrNull!),
    );
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        emit(PurchaseFormState.saved(data));
      case Failure(:final error):
        final onFields = error.fieldErrors.isNotEmpty;
        emit(
          s.copyWith(
            submitting: false,
            fieldErrors: onFields ? error.fieldErrors : const {},
            error: onFields ? null : error,
          ),
        );
    }
  }
}
