import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'barcode_scan_state.freezed.dart';

/// What the scanner tells the worker about the last code.
@freezed
sealed class ScanNotice with _$ScanNotice {
  /// Sale: one more of [product] (now [count] scanned in this session).
  const factory added({required ProductModel product, required int count}) =
      ScanNoticeAdded;

  /// Sale: there is no more of [product] in stock.
  const factory stockLimit({required ProductModel product}) =
      ScanNoticeStockLimit;

  /// No product has [code]. Scanning waits until the sheet is closed.
  const factory unknown({required ProductCode code}) = ScanNoticeUnknown;

  /// The code was misread (bad check digit, broken label).
  const factory misread() = ScanNoticeMisread;

  /// The lookup failed (offline, server). [code] can be tried again.
  const factory failed({required ProductCode code, required ApiError error}) =
      ScanNoticeFailed;
}

@freezed
sealed class BarcodeScanState with _$BarcodeScanState {
  /// The camera is reading. [busy] while a code is being looked up or
  /// the unknown-code sheet is open: new codes are ignored.
  const factory scanning({
    required ScanPurpose purpose,
    @Default(<ScannedLineModel>[]) List<ScannedLineModel> lines,
    @Default(false) bool busy,
    ScanNotice? notice,
  }) = BarcodeScanScanning;

  /// Done: the screen closes with [outcome].
  const factory done({required ScanOutcomeModel outcome}) = BarcodeScanDone;
}
