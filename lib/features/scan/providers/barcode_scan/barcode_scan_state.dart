import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'barcode_scan_state.freezed.dart';

/// What the scanner tells the worker about the last code.
@freezed
sealed class ScanNotice with _$ScanNotice {
  /// Sale: the server added [quantity] of the product; the invoice now has
  /// [onInvoice]. "تراجع" takes [quantity] off again.
  const factory added({
    required int itemId,
    required String name,
    required int quantity,
    required int onInvoice,
    String? unit,
  }) = ScanNoticeAdded;

  /// Sale: "تراجع" took the last scan off the invoice.
  const factory undone({required String name}) = ScanNoticeUndone;

  /// Sale: the server refused (no stock, no price…).
  const factory refused(ApiError error) = ScanNoticeRefused;

  /// Sale: the server is not sure. Scanning waits until the worker picks
  /// one of [candidates] or closes the sheet.
  const factory choose({
    required int? scanId,
    required List<ProductModel> candidates,
  }) = ScanNoticeChoose;

  /// Sale: [product] was picked without reading a unit's barcode, and it has
  /// several units. Scanning waits until the worker picks one or closes the
  /// sheet. [scanId]: the scan it answers, when there is one.
  const factory chooseUnit({
    required ProductModel product,
    required int? scanId,
  }) = ScanNoticeChooseUnit;

  /// No product has [code]. Scanning waits until the sheet is closed.
  const factory unknown({required ProductCode code}) = ScanNoticeUnknown;

  /// The code was misread (bad check digit, broken label).
  const factory misread() = ScanNoticeMisread;

  /// No answer (offline, server). [code] can be tried again.
  const factory failed({required ProductCode code, required ApiError error}) =
      ScanNoticeFailed;
}

@freezed
sealed class BarcodeScanState with _$BarcodeScanState {
  /// The camera is reading. [busy] while a code is being looked up or
  /// a sheet is open: new codes are ignored.
  const factory scanning({
    required ScanPurpose purpose,

    /// Sale: how many the invoice gained since the scanner opened.
    @Default(0) int added,
    @Default(false) bool busy,
    ScanNotice? notice,
  }) = BarcodeScanScanning;

  /// Done: the screen closes with [outcome].
  const factory done({required ScanOutcomeModel outcome}) = BarcodeScanDone;
}
