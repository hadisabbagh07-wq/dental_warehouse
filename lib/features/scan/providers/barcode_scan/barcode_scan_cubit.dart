import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_scan_model.dart';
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
/// * Sale: the server finds the barcode and adds one to the open sale at
///   once; "تراجع" takes it off; the scanner stays open. A code the scan
///   does not know may still be a product code: that is looked up and added
///   like a tapped product. When the server is not sure the worker picks.
/// * Catalog and returns: a known code finishes with that product.
/// * Barcode field: a readable code finishes with its text; no lookup.
/// * Unknown code: scanning waits until the worker closes the sheet or
///   chooses "بحث بالاسم".
///
/// A scan is never sent again on its own. When its answer was lost, the
/// sale is read first, so a scan that did arrive is not added twice.
class BarcodeScanCubit extends Cubit<BarcodeScanState> {
  new(
    this._reader,
    this._sale,
    this.request, {
    DateTime Function()? clock,
    this.repeatWindow = const Duration(milliseconds: 1500),
  }) : _clock = clock ?? DateTime.now,
       _unitsBefore = _unitsOf(_sale.state),
       super(BarcodeScanState.scanning(purpose: request.purpose));

  final CatalogReader _reader;
  final SaleDraftCubit _sale;
  final ScanRequestModel request;
  final DateTime Function() _clock;
  final Duration repeatWindow;

  /// Units on the invoice when the scanner opened.
  final int _unitsBefore;

  String? _lastText;
  DateTime? _lastAt;

  /// A scan whose answer was lost, and the invoice before it.
  ({ProductCode code, InvoiceModel before})? _lost;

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
    if (s is! BarcodeScanScanning || s.busy) return;
    if (s.notice case ScanNoticeFailed(:final code)) await _lookUp(code, s);
  }

  /// A product the worker confirmed on the photo screen: added to the sale,
  /// or opened from the catalog.
  Future<void> onPicked(ProductModel product) async {
    final s = state;
    if (s is! BarcodeScanScanning) return;
    if (request.purpose != ScanPurpose.sale) {
      emit(BarcodeScanState.done(outcome: ScanOutcomeModel(open: product)));
      return;
    }
    emit(s.copyWith(busy: true));
    await _add(product, ProductCode.parse(product.productCode));
  }

  /// The product picked for a scan the server was not sure about.
  Future<void> choose(ProductModel product) async {
    final s = state;
    if (s is! BarcodeScanScanning) return;
    if (s.notice case ScanNoticeChoose(:final scanId)) {
      await _add(product, ProductCode.parse(product.productCode), scanId);
    }
  }

  /// The unit picked for a product with several.
  Future<void> chooseUnit(ProductUnitModel unit) async {
    final s = state;
    if (s is! BarcodeScanScanning) return;
    if (s.notice case ScanNoticeChooseUnit(:final product, :final scanId)) {
      await _send(
        product,
        unit,
        ProductCode.parse(product.productCode),
        scanId,
      );
    }
  }

  /// "تراجع": takes the last scan off the invoice again.
  Future<void> undo() async {
    final s = state;
    if (s is! BarcodeScanScanning || s.busy) return;
    if (s.notice case ScanNoticeAdded(
      :final itemId,
      :final name,
      :final quantity,
    )) {
      emit(s.copyWith(busy: true));
      await _sale.idle();
      final line = _invoice?.items.where((i) => i.id == itemId).firstOrNull;
      if (line != null) {
        await (line.quantity > quantity
            ? _sale.setQuantity(line.id, line.quantity - quantity)
            : _sale.removeItem(line.id));
      }
      final error = _takeError();
      _show(
        error == null
            ? ScanNotice.undone(name: name)
            : ScanNotice.refused(error),
      );
    }
  }

  /// A sheet was closed: scan again.
  void resume() => _show(null);

  /// "بحث بالاسم": close the scanner. [photoLines]: what was read from a
  /// photo that did not recognize the product.
  void searchByName({List<String> photoLines = const []}) =>
      _finish(searchByName: true, photoLines: photoLines);

  /// "تم", close or back.
  void finish() => _finish();

  void _finish({
    bool searchByName = false,
    List<String> photoLines = const [],
  }) {
    if (isClosed || state is! BarcodeScanScanning) return;
    emit(
      BarcodeScanState.done(
        outcome: ScanOutcomeModel(
          searchByName: searchByName,
          photoLines: photoLines,
        ),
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
    if (request.purpose == ScanPurpose.sale) return await _sell(code);
    final product = await _find(code);
    if (product == null || isClosed || state is! BarcodeScanScanning) return;
    emit(BarcodeScanState.done(outcome: ScanOutcomeModel(open: product)));
  }

  /// The product with [code]; null after saying why there is none.
  Future<ProductModel?> _find(ProductCode code) async {
    switch (await _reader.byCode(code.value)) {
      case Success(:final data):
        return data;
      case Failure(:final error) when error.type == ApiErrorType.notFound:
        // Stays busy: the sheet decides what happens next.
        _show(ScanNotice.unknown(code: code), busy: true);
      case Failure(:final error):
        _show(ScanNotice.failed(code: code, error: error));
    }
    return null;
  }

  Future<void> _sell(ProductCode code) async {
    if (!await _caughtUp(code)) return;
    SaleScanModel? answer;
    await _change(
      code,
      () async => answer = await _sale.scan(code.value),
      onRefused: (error) async {
        // Not a barcode the scan knows, or no first price: the product is
        // looked up (by product code too) and added on a price it has.
        final again = switch (error.code) {
          ApiCodes.productNotFound || ApiCodes.priceMissing => true,
          _ => false,
        };
        if (!again) return _show(ScanNotice.refused(error));
        final product = await _find(code);
        if (product == null) return;
        if (product.startTier == null && !product.hasUnitChoice) {
          return _show(ScanNotice.refused(error));
        }
        await _add(product, code);
      },
      onUnchanged: () async => switch (answer) {
        final answer? => await _ask(code, answer),
        null => _show(null),
      },
    );
  }

  /// Reads the sale again when it is offline or an answer was lost. False
  /// when there is nothing left to send: still no answer, or the lost scan
  /// of [code] turns out to have arrived.
  Future<bool> _caughtUp(ProductCode code) async {
    await _sale.idle();
    final lost = _lost;
    final offline = switch (_sale.state) {
      SaleDraftReady(:final offline) => offline,
      _ => false,
    };
    if (lost == null && !offline) return true;
    await _sale.refresh();
    if (_sale.state case SaleDraftReady(:final error?)) {
      _show(ScanNotice.failed(code: code, error: error));
      return false;
    }
    _lost = null;
    final now = _invoice;
    if (lost == null || lost.code != code || now == null) return true;
    final arrived = _gained(lost.before, now);
    if (arrived == null) return true;
    _show(arrived);
    return false;
  }

  /// Adds one of [product]: in the unit whose barcode was read, or after
  /// asking which one when it has several.
  Future<void> _add(
    ProductModel product,
    ProductCode code, [
    int? scanId,
  ]) async {
    final unit =
        product.matchedUnit ??
        (product.hasUnitChoice ? null : product.baseUnit);
    if (unit == null && product.hasUnitChoice) {
      return _show(
        ScanNotice.chooseUnit(product: product, scanId: scanId),
        busy: true,
      );
    }
    await _send(product, unit, code, scanId);
  }

  Future<void> _send(
    ProductModel product,
    ProductUnitModel? unit,
    ProductCode code,
    int? scanId,
  ) async {
    final tier = unit == null ? product.startTier : unit.startTier;
    if (scanId == null && !await _caughtUp(code)) return;
    await _change(
      code,
      () => scanId == null
          ? _sale.addProduct(product.id, tier: tier, unit: unit)
          : _sale.confirmScan(scanId, product.id, tier: tier, unit: unit),
    );
  }

  /// Runs [send] and shows what it did to the invoice. [code] is what
  /// "إعادة المحاولة" tries again when no answer came.
  Future<void> _change(
    ProductCode code,
    Future<void> Function() send, {
    Future<void> Function(ApiError error)? onRefused,
    Future<void> Function()? onUnchanged,
  }) async {
    await _sale.idle();
    final before = _invoice;
    if (before == null) return _finish();
    await send();
    final error = _takeError();
    final now = _invoice;
    // The sale expired meanwhile: its screen says so.
    if (now == null) return _finish();
    if (error != null) {
      if (_isLost(error)) {
        _lost = (code: code, before: before);
        return _show(ScanNotice.failed(code: code, error: error));
      }
      if (onRefused != null) return await onRefused(error);
      return _show(ScanNotice.refused(error));
    }
    if (_gained(before, now) case final added?) return _show(added);
    if (onUnchanged != null) return await onUnchanged();
    _show(null);
  }

  /// The server may have done it: no answer, or it broke on the way.
  static bool _isLost(ApiError error) =>
      error.isOffline || error.type == ApiErrorType.server;

  Future<void> _ask(ProductCode code, SaleScanModel answer) async {
    final loaded = await Future.wait([
      for (final c in answer.candidates) _reader.product(c.productId),
    ]);
    final candidates = [
      for (final result in loaded)
        if (result case Success(:final data)
            when data.startTier != null || data.hasUnitChoice)
          data,
    ];
    _show(
      candidates.isEmpty
          ? ScanNotice.unknown(code: code)
          : ScanNotice.choose(
              scanId: answer.scanId,
              candidates: List.unmodifiable(candidates),
            ),
      busy: true,
    );
  }

  InvoiceModel? get _invoice => switch (_sale.state) {
    SaleDraftReady(:final invoice) => invoice,
    _ => null,
  };

  /// The refusal of the last change. It is told here, so the sale screen
  /// does not say it again; being offline stays, it is true there too.
  ApiError? _takeError() {
    if (_sale.state case SaleDraftReady(:final error?, :final offline)) {
      if (!offline) _sale.dismissError();
      return error;
    }
    return null;
  }

  static ScanNotice? _gained(InvoiceModel before, InvoiceModel now) {
    final had = {for (final i in before.items) i.id: i.quantity};
    for (final i in now.items) {
      final gained = i.quantity - (had[i.id] ?? 0);
      if (gained > 0) {
        return ScanNotice.added(
          itemId: i.id,
          unit: i.unitName,
          name: i.productName,
          quantity: gained,
          onInvoice: i.quantity,
        );
      }
    }
    return null;
  }

  static int _unitsOf(SaleDraftState sale) => switch (sale) {
    SaleDraftReady(:final invoice) => invoice.items.fold(
      0,
      (sum, i) => sum + i.quantity,
    ),
    _ => 0,
  };

  void _show(ScanNotice? notice, {bool busy = false}) {
    if (isClosed) return;
    if (state case final BarcodeScanScanning s) {
      final added = _unitsOf(_sale.state) - _unitsBefore;
      emit(
        s.copyWith(
          busy: busy,
          added: request.purpose == ScanPurpose.sale && added > 0 ? added : 0,
          notice: notice,
        ),
      );
    }
  }
}
