import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:dental_warehouse/features/scan/providers/barcode_scan/barcode_scan_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/scan/providers/barcode_scan/barcode_scan_state.dart';

/// Turns camera reads into products.
///
/// * Every read is classified first ([ProductCode.parse]); a misread is
///   said so and never looked up.
/// * The same text read again within [repeatWindow] is ignored (the
///   camera sees one label many times a second).
/// * Sale: a known code adds one, up to the stock left after what is
///   already on the sale; the scanner stays open.
/// * Catalog: a known code finishes with that product.
/// * Barcode field: a readable code finishes with its text; no lookup.
/// * Unknown code: scanning waits until the worker closes the sheet or
///   chooses "بحث بالاسم".
class BarcodeScanCubit extends Cubit<BarcodeScanState> {
  new(
    this._reader,
    this.request, {
    DateTime Function()? clock,
    this.repeatWindow = const Duration(milliseconds: 1500),
  }) : _clock = clock ?? DateTime.now,
       super(BarcodeScanState.scanning(purpose: request.purpose));

  final CatalogReader _reader;
  final ScanRequestModel request;
  final DateTime Function() _clock;
  final Duration repeatWindow;

  String? _lastText;
  DateTime? _lastAt;

  /// A code from the camera, or typed by hand ([typed] skips the repeat
  /// filter: typing the same code twice is deliberate).
  Future<void> onCode(String raw, {bool typed = false}) async {
    final s = state;
    if (s is! BarcodeScanScanning || s.busy) return;
    final now = _clock();
    final text = raw.trim();
    if (!typed &&
        text == _lastText &&
        _lastAt != null &&
        now.difference(_lastAt!) < repeatWindow) {
      return;
    }
    _lastText = text;
    _lastAt = now;
    await _lookUp(ProductCode.parse(text), s);
  }

  /// "حاول مرة أخرى" after a failed lookup.
  Future<void> retry() async {
    final s = state;
    if (s is! BarcodeScanScanning) return;
    if (s.notice case ScanNoticeFailed(:final code)) {
      await _lookUp(code, s.copyWith(busy: false));
    }
  }

  /// A product the worker confirmed on the photo screen: handled like a
  /// scanned code (sale: add one up to the stock; catalog: open it).
  void onPicked(ProductModel product) {
    final s = state;
    if (s is! BarcodeScanScanning) return;
    if (request.purpose == ScanPurpose.catalog) {
      emit(BarcodeScanState.done(outcome: ScanOutcomeModel(open: product)));
    } else {
      emit(_add(s.copyWith(busy: false, notice: null), product));
    }
  }

  /// The unknown-code sheet was closed: scan again.
  void resume() {
    final s = state;
    if (s is BarcodeScanScanning) {
      emit(s.copyWith(busy: false, notice: null));
    }
  }

  /// "بحث بالاسم": close, keeping what was scanned.
  void searchByName() => _finish(searchByName: true);

  /// "تم", close or back: return what was scanned.
  void finish() => _finish();

  void _finish({bool searchByName = false}) {
    final s = state;
    if (s is! BarcodeScanScanning) return;
    emit(
      BarcodeScanState.done(
        outcome: ScanOutcomeModel(added: s.lines, searchByName: searchByName),
      ),
    );
  }

  Future<void> _lookUp(ProductCode code, BarcodeScanScanning s) async {
    if (code is InvalidProductCode) {
      emit(s.copyWith(notice: const ScanNotice.misread()));
      return;
    }
    if (request.purpose == ScanPurpose.barcode) {
      emit(BarcodeScanState.done(outcome: ScanOutcomeModel(code: code.value)));
      return;
    }
    emit(s.copyWith(busy: true));
    final result = await _reader.byCode(code.value);
    if (isClosed) return;
    final now = state;
    if (now is! BarcodeScanScanning) return;
    switch (result) {
      case Success(:final data) when request.purpose == ScanPurpose.catalog:
        emit(BarcodeScanState.done(outcome: ScanOutcomeModel(open: data)));
      case Success(:final data):
        emit(_add(now, data));
      case Failure(:final error) when error.type == ApiErrorType.notFound:
        // Stays busy: the sheet decides what happens next.
        emit(now.copyWith(notice: ScanNotice.unknown(code: code)));
      case Failure(:final error):
        emit(
          now.copyWith(
            busy: false,
            notice: ScanNotice.failed(code: code, error: error),
          ),
        );
    }
  }

  BarcodeScanScanning _add(BarcodeScanScanning s, ProductModel product) {
    final index = s.lines.indexWhere((l) => l.product.id == product.id);
    final scanned = index < 0 ? 0 : s.lines[index].quantity;
    final onSale = request.inCart[product.id] ?? 0;
    if (scanned + onSale >= product.stockQuantity) {
      return s.copyWith(
        busy: false,
        notice: ScanNotice.stockLimit(product: product),
      );
    }
    final line = ScannedLineModel(product: product, quantity: scanned + 1);
    final lines = index < 0
        ? [...s.lines, line]
        : ([...s.lines]..[index] = line);
    return s.copyWith(
      busy: false,
      lines: List.unmodifiable(lines),
      notice: ScanNotice.added(product: product, count: line.quantity),
    );
  }
}
