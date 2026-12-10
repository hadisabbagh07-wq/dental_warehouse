import 'package:mobile_scanner/mobile_scanner.dart';

/// Finds barcodes on a still photo. An interface so tests run without
/// the camera plugin.
abstract interface class PhotoBarcodeReader {
  /// The text of every barcode on the photo at [path]; empty when there
  /// is none. Throws when the reader fails.
  Future<List<String>> read(String path);
}

/// [PhotoBarcodeReader] over `mobile_scanner`'s image analysis, with the
/// same formats as the live scanner. Needs no running camera.
final class MobileScannerPhotoReader implements PhotoBarcodeReader {
  new();

  static const List<BarcodeFormat> _formats = [
    BarcodeFormat.ean13,
    BarcodeFormat.ean8,
    BarcodeFormat.upcA,
    BarcodeFormat.upcE,
    BarcodeFormat.code128,
    BarcodeFormat.dataMatrix,
  ];

  MobileScannerController? _controller;

  @override
  Future<List<String>> read(String path) async {
    final controller = _controller ??= MobileScannerController(
      autoStart: false,
      formats: _formats,
    );
    final capture = await controller.analyzeImage(path, formats: _formats);
    return [
      for (final barcode in capture?.barcodes ?? const <Barcode>[])
        if (barcode.rawValue case final text? when text.trim().isNotEmpty)
          text.trim(),
    ];
  }

  Future<void> close() async {
    await _controller?.dispose();
    _controller = null;
  }
}
